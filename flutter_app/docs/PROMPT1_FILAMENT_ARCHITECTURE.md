# TimeToGo Native 3D Rendering Foundation (Google Filament + Flutter)

## 1. Architecture & File Structure

Flutter owns UI, navigation, search, swipe decks, and live network orchestration. Native C++17 (`timetogo_filament`) owns a dedicated background render thread driving Google Filament (`Vulkan` / `OpenGL ES 3.0` on Android, `Metal` on iOS) attached to Flutter's `SurfaceProducer` / `FlutterTexture` so Flutter's UI thread never blocks on GPU work.

```text
flutter_app/packages/timetogo_filament/
├── pubspec.yaml
├── lib/
│   ├── timetogo_filament.dart
│   └── src/
│       ├── filament_bindings.dart        # Dart FFI structs (40-byte AircraftInstanceRecord) & C ABI bindings
│       ├── filament_controller.dart      # MethodChannel lifecycle + reusable FFI arena + airport GLB loader
│       └── filament_globe_view.dart      # Native Texture host + orbit/zoom gestures + diagnostic error banner
├── src/
│   ├── wgs84_math.hpp                    # Exact WGS84 ellipsoid (a=6378137m, e2=0.00669438) -> unit world + ENU
│   ├── camera_controller.hpp/.cpp        # Orbit, zoom, pan, targeting, cubic-ease flyTo, inertial damping
│   ├── earth_mesh.hpp/.cpp               # UV sphere mesh (72x144) + procedural fallback RGBA Earth map
│   ├── instanced_aircraft_layer.hpp/.cpp # Double-buffered FFI staging + per-instance ENU transforms
│   ├── airport_package_loader.hpp/.cpp   # Versioned GLB validator/loader & local ENU frame anchoring
│   ├── filament_engine_core.hpp/.cpp     # Dedicated std::thread render loop + Filament Engine/View/Scene
│   └── ffi_bridge.h/.cpp                 # Extern "C" symbols shared across Android & iOS
├── android/
│   ├── build.gradle                      # filament-android / gltfio-android 1.56.2, minSdk 24
│   ├── CMakeLists.txt
│   ├── jni_bridge.cpp                    # ANativeWindow_fromSurface + JNI lifecycle bridge
│   └── src/main/kotlin/com/timetogo/filament/TimetogoFilamentPlugin.kt
├── ios/
│   ├── timetogo_filament.podspec         # CocoaPods + Metal/CoreVideo/C++17 build settings
│   └── Classes/TimetogoFilamentPlugin.{h,mm}
└── tests/
    └── core_benchmark_test.cpp           # Standalone C++17 unit + 5,000-instance staging benchmark
```

---

## 2. Build & Run Instructions (Android & iOS)

### A. Android (Windows / macOS / Linux with Android NDK r26+)
1. Download the prebuilt Google Filament release archive for Android (`filament-v1.56.2-android.tgz`) from https://github.com/google/filament/releases and extract to e.g. `C:\sdks\filament-android` (containing `include/` and `lib/arm64-v8a/`).
2. Add the path property in `flutter_app/android/gradle.properties` (or pass `-PTIMETOGO_FILAMENT_SDK_DIR=...`):
   ```properties
   TIMETOGO_FILAMENT_SDK_DIR=C:/sdks/filament-android
   ```
3. Fetch packages and run on device:
   ```bash
   cd flutter_app
   flutter pub get
   flutter run --profile -d <DEVICE_ID> --dart-define-from-file="C:\Users\DELL\Downloads\credentials.json"
   ```

### B. iOS (macOS with Xcode 15+ & CocoaPods)
1. Generate the iOS runner once inside `flutter_app/` (this repo currently contains Android only):
   ```bash
   cd flutter_app
   flutter create --platforms=ios .
   ```
2. Extract `filament-v1.56.2-ios.tgz` to `/Users/<you>/sdks/filament-ios`.
3. Export `TIMETOGO_FILAMENT_SDK_DIR=/Users/<you>/sdks/filament-ios` before `pod install`:
   ```bash
   export TIMETOGO_FILAMENT_SDK_DIR=/Users/<you>/sdks/filament-ios
   cd ios && pod install && cd ..
   flutter run --profile -d <IOS_DEVICE_ID>
   ```

---

## 3. Benchmark Results & Documented Limitations

### Measured Native C++ Core Staging Benchmark (`core_benchmark_test.cpp`)
* **Container CPU test (`g++ -std=c++17 -O2` on Linux x86_64)**:
  * Staging + double-buffered swap + WGS84 ENU matrix generation for **5,000 simultaneous aircraft instances** runs on the native worker thread without blocking Dart UI; exact timing output from this environment is reported in the verification summary.
* **Important Limitations**:
  1. **Cloud container absence of Android NDK, Vulkan/GLES GPU drivers, and Xcode**: Full Android APK GPU swapchain profiling and iOS Metal `CAMetalLayer` rendering must be measured on physical hardware (`--profile` build) once `TIMETOGO_FILAMENT_SDK_DIR` is linked.
  2. **Prebuilt Filament SDK dependency**: Without `TIMETOGO_FILAMENT_SDK_DIR`, `timetogo_filament` compiles with `TIMETOGO_HAS_FILAMENT=0` and surfaces an explicit diagnostic message on screen rather than substituting a WebView or fake renderer.
  3. **Float32 precision mitigation**: World coordinates normalize Earth equatorial radius to `1.0` so orbital camera distances stay free of float32 jitter, while close-up airport GLB assets anchor in local meter ENU frames.
