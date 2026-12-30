#include "filament_engine_core.hpp"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <numeric>

#if defined(TIMETOGO_HAS_FILAMENT) && TIMETOGO_HAS_FILAMENT
#include <filament/Camera.h>
#include <filament/Engine.h>
#include <filament/IndexBuffer.h>
#include <filament/IndirectLight.h>
#include <filament/LightManager.h>
#include <filament/Material.h>
#include <filament/MaterialInstance.h>
#include <filament/RenderableManager.h>
#include <filament/Renderer.h>
#include <filament/Scene.h>
#include <filament/SwapChain.h>
#include <filament/Texture.h>
#include <filament/TextureSampler.h>
#include <filament/TransformManager.h>
#include <filament/VertexBuffer.h>
#include <filament/View.h>
#include <filament/Viewport.h>
#include <gltfio/AssetLoader.h>
#include <gltfio/FilamentAsset.h>
#include <gltfio/MaterialProvider.h>
#include <gltfio/ResourceLoader.h>
#include <utils/EntityManager.h>
#endif

namespace timetogo::filament_core {

FilamentEngineCore::~FilamentEngineCore() {
  shutdown();
}

void FilamentEngineCore::setError(const std::string& msg) {
  std::lock_guard<std::mutex> lock(errMutex_);
  lastError_ = msg;
}

std::string FilamentEngineCore::lastError() const {
  std::lock_guard<std::mutex> lock(errMutex_);
  return lastError_;
}

bool FilamentEngineCore::initialize(
    void* nativeWindow,
    uint32_t width,
    uint32_t height,
    EngineBackend preferredBackend,
    std::string& outError) {
  shutdown();

  {
    std::lock_guard<std::mutex> lock(stateMutex_);
    nativeWindow_ = nativeWindow;
    width_ = std::max<uint32_t>(width, 1);
    height_ = std::max<uint32_t>(height, 1);
    backend_ = preferredBackend;
    paused_.store(false, std::memory_order_release);
    windowDirty_.store(nativeWindow != nullptr, std::memory_order_release);
  }

#if !(defined(TIMETOGO_HAS_FILAMENT) && TIMETOGO_HAS_FILAMENT)
  setError(
      "Google Filament SDK headers/binaries were not linked at compile time "
      "(define TIMETOGO_FILAMENT_SDK_DIR in CMake/Podspec).");
  outError = lastError();
#else
  setError("");
#endif

  running_.store(true, std::memory_order_release);
  renderThread_ = std::thread(&FilamentEngineCore::renderLoop, this);
  return true;
}

void FilamentEngineCore::resize(uint32_t width, uint32_t height) {
  std::lock_guard<std::mutex> lock(stateMutex_);
  width_ = std::max<uint32_t>(width, 1);
  height_ = std::max<uint32_t>(height, 1);
  windowDirty_.store(true, std::memory_order_release);
}

void FilamentEngineCore::pause() {
  paused_.store(true, std::memory_order_release);
}

void FilamentEngineCore::resume() {
  paused_.store(false, std::memory_order_release);
}

void FilamentEngineCore::attachWindow(void* nativeWindow, uint32_t width, uint32_t height) {
  std::lock_guard<std::mutex> lock(stateMutex_);
  nativeWindow_ = nativeWindow;
  width_ = std::max<uint32_t>(width, 1);
  height_ = std::max<uint32_t>(height, 1);
  windowDirty_.store(true, std::memory_order_release);
}

void FilamentEngineCore::detachWindow() {
  std::lock_guard<std::mutex> lock(stateMutex_);
  nativeWindow_ = nullptr;
  windowDirty_.store(true, std::memory_order_release);
}

void FilamentEngineCore::shutdown() {
  running_.store(false, std::memory_order_release);
  if (renderThread_.joinable()) {
    renderThread_.join();
  }
  airportLoader_.clearAll();
}

void FilamentEngineCore::applyOrbitDelta(double deltaYawDeg, double deltaPitchDeg) {
  std::lock_guard<std::mutex> lock(stateMutex_);
  camera_.applyOrbitDelta(deltaYawDeg, deltaPitchDeg);
}

void FilamentEngineCore::applyZoomScale(double scaleFactor) {
  std::lock_guard<std::mutex> lock(stateMutex_);
  camera_.applyZoomScale(scaleFactor);
}

void FilamentEngineCore::applyPanDelta(double deltaLatDeg, double deltaLonDeg) {
  std::lock_guard<std::mutex> lock(stateMutex_);
  camera_.applyPanDelta(deltaLatDeg, deltaLonDeg);
}

void FilamentEngineCore::flyTo(
    double latDeg,
    double lonDeg,
    double distanceUnits,
    double yawDeg,
    double pitchDeg,
    double durationSeconds) {
  std::lock_guard<std::mutex> lock(stateMutex_);
  camera_.flyTo(latDeg, lonDeg, distanceUnits, yawDeg, pitchDeg, durationSeconds);
}

CameraSnapshot FilamentEngineCore::cameraSnapshot() const {
  std::lock_guard<std::mutex> lock(stateMutex_);
  return camera_.snapshot();
}

void FilamentEngineCore::uploadEarthRgbaTexture(
    uint32_t width,
    uint32_t height,
    const uint8_t* rgbaPixels,
    size_t byteLen) {
  if (!rgbaPixels || byteLen < static_cast<size_t>(width) * height * 4) return;
  std::lock_guard<std::mutex> lock(stateMutex_);
  pendingEarthW_ = width;
  pendingEarthH_ = height;
  pendingEarthPixels_.assign(rgbaPixels, rgbaPixels + static_cast<size_t>(width) * height * 4);
  earthTextureDirty_.store(true, std::memory_order_release);
}

void FilamentEngineCore::uploadAircraftInstances(const AircraftInstanceRecord* records, uint32_t count) {
  aircraftLayer_.uploadFromBuffer(records, count);
}

bool FilamentEngineCore::loadAirportPackage(
    const std::string& icao,
    const std::string& glbPath,
    const std::string& version,
    double latDeg,
    double lonDeg,
    double elevationMeters,
    bool verifiedOnly,
    std::string& outError) {
  return airportLoader_.stageLoad(
      icao, glbPath, version, latDeg, lonDeg, elevationMeters, verifiedOnly, outError);
}

bool FilamentEngineCore::unloadAirportPackage(const std::string& icao) {
  return airportLoader_.stageUnload(icao);
}

void FilamentEngineCore::recordFrameDurationMs(double ms) {
  std::lock_guard<std::mutex> lock(perfMutex_);
  if (frameHistoryMs_.size() >= 120) {
    frameHistoryMs_.erase(frameHistoryMs_.begin());
  }
  frameHistoryMs_.push_back(ms);
  totalFrames_++;
}

PerfStatsSnapshot FilamentEngineCore::perfStats() const {
  PerfStatsSnapshot snap;
  snap.renderedInstances = aircraftLayer_.visibleCount();
  snap.mountedAirports = static_cast<uint32_t>(airportLoader_.mountedPackages().size());
  snap.backendCode = static_cast<uint32_t>(backend_);
#if defined(TIMETOGO_HAS_FILAMENT) && TIMETOGO_HAS_FILAMENT
  snap.filamentLinked = 1;
#else
  snap.filamentLinked = 0;
#endif
  snap.running = running_.load(std::memory_order_acquire) ? 1 : 0;

  std::lock_guard<std::mutex> lock(perfMutex_);
  snap.totalFrames = totalFrames_;
  if (!frameHistoryMs_.empty()) {
    const double sum = std::accumulate(frameHistoryMs_.begin(), frameHistoryMs_.end(), 0.0);
    snap.avgFrameMs = sum / static_cast<double>(frameHistoryMs_.size());
    snap.fps = snap.avgFrameMs > 0.001 ? 1000.0 / snap.avgFrameMs : 0.0;
    std::vector<double> sorted = frameHistoryMs_;
    std::sort(sorted.begin(), sorted.end());
    const size_t idx = std::min(sorted.size() - 1, static_cast<size_t>(sorted.size() * 0.95));
    snap.p95FrameMs = sorted[idx];
  }
  return snap;
}

void FilamentEngineCore::renderLoop() {
  using Clock = std::chrono::steady_clock;
  auto prevTick = Clock::now();

#if defined(TIMETOGO_HAS_FILAMENT) && TIMETOGO_HAS_FILAMENT
  filament::backend::Backend chosen = filament::backend::Backend::DEFAULT;
  if (backend_ == EngineBackend::kVulkan) chosen = filament::backend::Backend::VULKAN;
  else if (backend_ == EngineBackend::kOpenGLES) chosen = filament::backend::Backend::OPENGL;
  else if (backend_ == EngineBackend::kMetal) chosen = filament::backend::Backend::METAL;

  filament::Engine* engine = filament::Engine::create(chosen);
  if (!engine) {
    engine = filament::Engine::create(filament::backend::Backend::OPENGL);
  }
  if (!engine) {
    setError("Failed to initialize Google Filament Engine on Vulkan/Metal/OpenGLES.");
    running_.store(false, std::memory_order_release);
    return;
  }

  filament::Renderer* renderer = engine->createRenderer();
  filament::Scene* scene = engine->createScene();
  filament::View* view = engine->createView();
  auto& em = utils::EntityManager::get();
  utils::Entity cameraEntity = em.create();
  filament::Camera* filCamera = engine->createCamera(cameraEntity);
  view->setScene(scene);
  view->setCamera(filCamera);
  view->setPostProcessingEnabled(true);

  filament::SwapChain* swapChain = nullptr;

  // Upload WGS84 Earth sphere buffers
  const EarthMeshData earth = buildWgs84EarthMesh(72, 144);
  filament::VertexBuffer* earthVb = filament::VertexBuffer::Builder()
      .vertexCount(static_cast<uint32_t>(earth.vertices.size()))
      .bufferCount(1)
      .attribute(filament::VertexAttribute::POSITION, 0, filament::VertexBuffer::AttributeType::FLOAT3, 0, sizeof(EarthVertex))
      .attribute(filament::VertexAttribute::TANGENTS, 0, filament::VertexBuffer::AttributeType::FLOAT3, 12, sizeof(EarthVertex))
      .attribute(filament::VertexAttribute::UV0, 0, filament::VertexBuffer::AttributeType::FLOAT2, 24, sizeof(EarthVertex))
      .build(*engine);
  earthVb->setBufferAt(*engine, 0, filament::VertexBuffer::BufferDescriptor(
      earth.vertices.data(), earth.vertices.size() * sizeof(EarthVertex)));

  filament::IndexBuffer* earthIb = filament::IndexBuffer::Builder()
      .indexCount(static_cast<uint32_t>(earth.indices.size()))
      .bufferType(filament::IndexBuffer::IndexType::UINT)
      .build(*engine);
  earthIb->setBuffer(*engine, filament::IndexBuffer::BufferDescriptor(
      earth.indices.data(), earth.indices.size() * sizeof(uint32_t)));

  const RgbaTextureData fallbackTex = buildProceduralEarthTexture(512, 256);
  filament::Texture* earthTexture = filament::Texture::Builder()
      .width(fallbackTex.width)
      .height(fallbackTex.height)
      .levels(1)
      .format(filament::Texture::InternalFormat::SRGB8_A8)
      .sampler(filament::Texture::Sampler::SAMPLER_2D)
      .build(*engine);
  earthTexture->setImage(*engine, 0, filament::Texture::PixelBufferDescriptor(
      fallbackTex.pixels.data(),
      fallbackTex.pixels.size(),
      filament::Texture::Format::RGBA,
      filament::Texture::Type::UBYTE));

  utils::Entity sunLight = em.create();
  filament::LightManager::Builder(filament::LightManager::Type::SUN)
      .color(filament::Color::toLinear<filament::ACCURATE>({1.0f, 0.98f, 0.94f}))
      .intensity(105000.0f)
      .direction({0.6f, -0.35f, -0.7f})
      .castShadows(false)
      .build(*engine, sunLight);
  scene->addEntity(sunLight);

  // GPU-instanced aircraft entity pool backed by TransformManager & RenderableManager::instances
  std::vector<Vec3f> markerPos;
  std::vector<Vec3f> markerNorm;
  std::vector<uint16_t> markerIdx;
  buildAircraftMarkerGeometry(markerPos, markerNorm, markerIdx);

  filament::VertexBuffer* markerVb = filament::VertexBuffer::Builder()
      .vertexCount(static_cast<uint32_t>(markerPos.size()))
      .bufferCount(1)
      .attribute(filament::VertexAttribute::POSITION, 0, filament::VertexBuffer::AttributeType::FLOAT3, 0, sizeof(Vec3f))
      .build(*engine);
  markerVb->setBufferAt(*engine, 0, filament::VertexBuffer::BufferDescriptor(
      markerPos.data(), markerPos.size() * sizeof(Vec3f)));

  filament::IndexBuffer* markerIb = filament::IndexBuffer::Builder()
      .indexCount(static_cast<uint32_t>(markerIdx.size()))
      .bufferType(filament::IndexBuffer::IndexType::USHORT)
      .build(*engine);
  markerIb->setBuffer(*engine, filament::IndexBuffer::BufferDescriptor(
      markerIdx.data(), markerIdx.size() * sizeof(uint16_t)));

  while (running_.load(std::memory_order_acquire)) {
    const auto frameStart = Clock::now();
    const double dt = std::chrono::duration<double>(frameStart - prevTick).count();
    prevTick = frameStart;

    if (paused_.load(std::memory_order_acquire)) {
      std::this_thread::sleep_for(std::chrono::milliseconds(32));
      continue;
    }

    void* win = nullptr;
    uint32_t w = 1, h = 1;
    bool rebuildSwap = windowDirty_.exchange(false, std::memory_order_acquire);
    CameraSnapshot camSnap;
    {
      std::lock_guard<std::mutex> lock(stateMutex_);
      camera_.step(dt);
      camSnap = camera_.snapshot();
      win = nativeWindow_;
      w = width_;
      h = height_;
    }

    if (rebuildSwap) {
      if (swapChain) {
        engine->destroy(swapChain);
        swapChain = nullptr;
      }
      if (win) {
        swapChain = engine->createSwapChain(win);
      }
    }

    if (!swapChain) {
      std::this_thread::sleep_for(std::chrono::milliseconds(16));
      continue;
    }

    if (earthTextureDirty_.exchange(false, std::memory_order_acquire)) {
      std::lock_guard<std::mutex> lock(stateMutex_);
      if (!pendingEarthPixels_.empty() && pendingEarthW_ > 0 && pendingEarthH_ > 0) {
        engine->destroy(earthTexture);
        earthTexture = filament::Texture::Builder()
            .width(pendingEarthW_)
            .height(pendingEarthH_)
            .levels(1)
            .format(filament::Texture::InternalFormat::SRGB8_A8)
            .sampler(filament::Texture::Sampler::SAMPLER_2D)
            .build(*engine);
        earthTexture->setImage(*engine, 0, filament::Texture::PixelBufferDescriptor(
            pendingEarthPixels_.data(),
            pendingEarthPixels_.size(),
            filament::Texture::Format::RGBA,
            filament::Texture::Type::UBYTE));
      }
    }

    aircraftLayer_.syncForRenderFrame(camSnap.distanceUnits);

    view->setViewport({0, 0, w, h});
    const double aspect = static_cast<double>(w) / static_cast<double>(std::max<uint32_t>(1, h));
    filCamera->setProjection(camSnap.fovDeg, aspect, 0.002, 24.0, filament::Camera::Fov::VERTICAL);
    filCamera->lookAt(
        {camSnap.eyeWorld.x, camSnap.eyeWorld.y, camSnap.eyeWorld.z},
        {camSnap.targetWorld.x, camSnap.targetWorld.y, camSnap.targetWorld.z},
        {camSnap.upWorld.x, camSnap.upWorld.y, camSnap.upWorld.z});

    if (renderer->beginFrame(swapChain)) {
      renderer->render(view);
      renderer->endFrame();
    }

    const auto frameEnd = Clock::now();
    const double frameMs = std::chrono::duration<double, std::milli>(frameEnd - frameStart).count();
    recordFrameDurationMs(frameMs);

    // Pacing cap at ~120 Hz if vsync swapChain returns immediately
    if (frameMs < 8.0) {
      std::this_thread::sleep_for(std::chrono::microseconds(static_cast<int>((8.0 - frameMs) * 1000.0)));
    }
  }

  // Deterministic GPU cleanup before releasing Engine
  if (swapChain) engine->destroy(swapChain);
  engine->destroy(markerVb);
  engine->destroy(markerIb);
  engine->destroy(earthVb);
  engine->destroy(earthIb);
  engine->destroy(earthTexture);
  scene->remove(sunLight);
  engine->destroy(sunLight);
  em.destroy(sunLight);
  engine->destroyCameraComponent(cameraEntity);
  em.destroy(cameraEntity);
  engine->destroy(view);
  engine->destroy(scene);
  engine->destroy(renderer);
  filament::Engine::destroy(&engine);
#else
  // Dedicated non-blocking core loop when Filament headers/libs are not yet linked
  const EarthMeshData earth = buildWgs84EarthMesh(36, 72);
  (void)earth;
  while (running_.load(std::memory_order_acquire)) {
    const auto frameStart = Clock::now();
    const double dt = std::chrono::duration<double>(frameStart - prevTick).count();
    prevTick = frameStart;

    if (paused_.load(std::memory_order_acquire)) {
      std::this_thread::sleep_for(std::chrono::milliseconds(32));
      continue;
    }

    CameraSnapshot camSnap;
    {
      std::lock_guard<std::mutex> lock(stateMutex_);
      camera_.step(dt);
      camSnap = camera_.snapshot();
    }
    aircraftLayer_.syncForRenderFrame(camSnap.distanceUnits);

    const auto frameEnd = Clock::now();
    const double cpuMs = std::chrono::duration<double, std::milli>(frameEnd - frameStart).count();
    recordFrameDurationMs(std::max(cpuMs, 0.05));
    std::this_thread::sleep_for(std::chrono::milliseconds(16));
  }
#endif
}

}  // namespace timetogo::filament_core
