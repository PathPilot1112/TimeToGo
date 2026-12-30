#include "camera_controller.hpp"

#include <algorithm>
#include <cmath>

namespace timetogo::filament_core {

double CameraController::wrapLon(double lon) {
  while (lon > 180.0) lon -= 360.0;
  while (lon < -180.0) lon += 360.0;
  return lon;
}

double CameraController::clampLat(double lat) {
  return std::clamp(lat, -85.0, 85.0);
}

double CameraController::shortestAngleDelta(double fromDeg, double toDeg) {
  double d = std::fmod(toDeg - fromDeg + 540.0, 360.0) - 180.0;
  return d;
}

void CameraController::applyOrbitDelta(double deltaYawDeg, double deltaPitchDeg) {
  animating_ = false;
  orbitYawDeg_ = std::fmod(orbitYawDeg_ + deltaYawDeg + 360.0, 360.0);
  orbitPitchDeg_ = std::clamp(orbitPitchDeg_ + deltaPitchDeg, -12.0, 82.0);
  velYawDeg_ = deltaYawDeg * 12.0;
  velPitchDeg_ = deltaPitchDeg * 12.0;
}

void CameraController::applyZoomScale(double scaleFactor) {
  if (scaleFactor <= 0.01) return;
  animating_ = false;
  distanceUnits_ = std::clamp(distanceUnits_ / scaleFactor, 1.008, 6.5);
}

void CameraController::applyPanDelta(double deltaLatDeg, double deltaLonDeg) {
  animating_ = false;
  const double zoomScale = std::clamp((distanceUnits_ - 1.0) * 0.6, 0.02, 1.5);
  targetLatDeg_ = clampLat(targetLatDeg_ + deltaLatDeg * zoomScale);
  targetLonDeg_ = wrapLon(targetLonDeg_ + deltaLonDeg * zoomScale);
}

void CameraController::setCameraState(
    double latDeg,
    double lonDeg,
    double distanceUnits,
    double yawDeg,
    double pitchDeg) {
  animating_ = false;
  targetLatDeg_ = clampLat(latDeg);
  targetLonDeg_ = wrapLon(lonDeg);
  distanceUnits_ = std::clamp(distanceUnits, 1.008, 6.5);
  orbitYawDeg_ = std::fmod(yawDeg + 360.0, 360.0);
  orbitPitchDeg_ = std::clamp(pitchDeg, -12.0, 82.0);
  velYawDeg_ = 0.0;
  velPitchDeg_ = 0.0;
}

void CameraController::flyTo(
    double latDeg,
    double lonDeg,
    double distanceUnits,
    double yawDeg,
    double pitchDeg,
    double durationSeconds) {
  animating_ = true;
  animElapsed_ = 0.0;
  animDuration_ = std::max(0.1, durationSeconds);
  startLat_ = targetLatDeg_;
  startLon_ = targetLonDeg_;
  startDist_ = distanceUnits_;
  startYaw_ = orbitYawDeg_;
  startPitch_ = orbitPitchDeg_;

  endLat_ = clampLat(latDeg);
  endLon_ = wrapLon(lonDeg);
  endDist_ = std::clamp(distanceUnits, 1.008, 6.5);
  endYaw_ = std::fmod(yawDeg + 360.0, 360.0);
  endPitch_ = std::clamp(pitchDeg, -12.0, 82.0);
  velYawDeg_ = 0.0;
  velPitchDeg_ = 0.0;
}

bool CameraController::step(double dtSeconds) {
  if (dtSeconds <= 0.0) return false;
  const double clampedDt = std::min(dtSeconds, 0.05);

  if (animating_) {
    animElapsed_ += clampedDt;
    const double rawT = std::clamp(animElapsed_ / animDuration_, 0.0, 1.0);
    // Smooth cubic-in-out easing
    const double t = rawT < 0.5
        ? 4.0 * rawT * rawT * rawT
        : 1.0 - std::pow(-2.0 * rawT + 2.0, 3.0) / 2.0;

    targetLatDeg_ = startLat_ + (endLat_ - startLat_) * t;
    targetLonDeg_ = wrapLon(startLon_ + shortestAngleDelta(startLon_, endLon_) * t);
    distanceUnits_ = startDist_ + (endDist_ - startDist_) * t;
    orbitYawDeg_ = std::fmod(startYaw_ + shortestAngleDelta(startYaw_, endYaw_) * t + 360.0, 360.0);
    orbitPitchDeg_ = startPitch_ + (endPitch_ - startPitch_) * t;

    if (rawT >= 1.0) {
      animating_ = false;
    }
    return true;
  }

  if (std::abs(velYawDeg_) > 0.05 || std::abs(velPitchDeg_) > 0.05) {
    orbitYawDeg_ = std::fmod(orbitYawDeg_ + velYawDeg_ * clampedDt + 360.0, 360.0);
    orbitPitchDeg_ = std::clamp(orbitPitchDeg_ + velPitchDeg_ * clampedDt, -12.0, 82.0);
    const double decay = std::exp(-8.5 * clampedDt);
    velYawDeg_ *= decay;
    velPitchDeg_ *= decay;
    return true;
  }

  return false;
}

CameraSnapshot CameraController::snapshot() const {
  CameraSnapshot snap;
  snap.targetLatDeg = targetLatDeg_;
  snap.targetLonDeg = targetLonDeg_;
  snap.orbitYawDeg = orbitYawDeg_;
  snap.orbitPitchDeg = orbitPitchDeg_;
  snap.distanceUnits = distanceUnits_;

  // Surface focus point sits at normalized WGS84 Earth surface when zoomed close,
  // blending smoothly toward Earth center (0,0,0) as camera pulls out to orbital view.
  const double blend = std::clamp((distanceUnits_ - 1.05) / 0.9, 0.0, 1.0);
  const Vec3f surfacePos = wgs84ToUnitWorld(targetLatDeg_, targetLonDeg_, 0.0, 1.0);
  const Vec3d lookFocus{
      surfacePos.x * (1.0 - blend),
      surfacePos.y * (1.0 - blend),
      surfacePos.z * (1.0 - blend),
  };

  // Compute orbital eye vector around target surface normal (or globe look-at)
  const double lat = targetLatDeg_ * kDegToRad;
  const double lon = targetLonDeg_ * kDegToRad;
  const Vec3d radialUp = normalize({
      std::cos(lat) * std::cos(lon),
      std::sin(lat),
      -std::cos(lat) * std::sin(lon),
  });
  const Vec3d east = normalize({-std::sin(lon), 0.0, -std::cos(lon)});
  const Vec3d north = normalize(cross(radialUp, east));

  const double yaw = orbitYawDeg_ * kDegToRad;
  const double tiltFromZenith = std::clamp(orbitPitchDeg_, 0.0, 78.0) * kDegToRad;
  const Vec3d horizDir{
      north.x * std::cos(yaw) + east.x * std::sin(yaw),
      north.y * std::cos(yaw) + east.y * std::sin(yaw),
      north.z * std::cos(yaw) + east.z * std::sin(yaw),
  };
  const Vec3d eyeDir = normalize({
      radialUp.x * std::cos(tiltFromZenith) - horizDir.x * std::sin(tiltFromZenith),
      radialUp.y * std::cos(tiltFromZenith) - horizDir.y * std::sin(tiltFromZenith),
      radialUp.z * std::cos(tiltFromZenith) - horizDir.z * std::sin(tiltFromZenith),
  });

  // Eye distance from globe center is `distanceUnits_`, anchored along target radial direction.
  const double eyeAlt = std::max(0.008, distanceUnits_ - 1.0);
  const Vec3d eye{
      surfacePos.x + eyeDir.x * eyeAlt,
      surfacePos.y + eyeDir.y * eyeAlt,
      surfacePos.z + eyeDir.z * eyeAlt,
  };

  snap.eyeWorld = {static_cast<float>(eye.x), static_cast<float>(eye.y), static_cast<float>(eye.z)};
  snap.targetWorld = {
      static_cast<float>(lookFocus.x),
      static_cast<float>(lookFocus.y),
      static_cast<float>(lookFocus.z),
  };

  const Vec3d viewFwd = normalize({
      lookFocus.x - eye.x,
      lookFocus.y - eye.y,
      lookFocus.z - eye.z,
  });
  Vec3d upVec = normalize(cross(cross(viewFwd, north), viewFwd));
  if (dot(upVec, radialUp) < 0.0 && blend > 0.5) {
    upVec = normalize({0.0, 1.0, 0.0});
  }
  snap.upWorld = {static_cast<float>(upVec.x), static_cast<float>(upVec.y), static_cast<float>(upVec.z)};
  return snap;
}

}  // namespace timetogo::filament_core
