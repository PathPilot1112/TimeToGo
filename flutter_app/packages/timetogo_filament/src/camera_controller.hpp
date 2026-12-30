#pragma once

#include "wgs84_math.hpp"

namespace timetogo::filament_core {

struct CameraSnapshot {
  double targetLatDeg = 22.5;
  double targetLonDeg = 79.0;
  double orbitYawDeg = 0.0;
  double orbitPitchDeg = 18.0;
  double distanceUnits = 2.65;
  double fovDeg = 42.0;
  Vec3f eyeWorld{};
  Vec3f targetWorld{};
  Vec3f upWorld{0.0f, 1.0f, 0.0f};
};

class CameraController {
 public:
  CameraController() = default;

  void applyOrbitDelta(double deltaYawDeg, double deltaPitchDeg);
  void applyZoomScale(double scaleFactor);
  void applyPanDelta(double deltaLatDeg, double deltaLonDeg);
  void setCameraState(double latDeg, double lonDeg, double distanceUnits, double yawDeg, double pitchDeg);

  void flyTo(
      double latDeg,
      double lonDeg,
      double distanceUnits,
      double yawDeg,
      double pitchDeg,
      double durationSeconds);

  /// Advances smooth fly-to transition and inertial damping. Returns true if camera changed.
  bool step(double dtSeconds);

  CameraSnapshot snapshot() const;

 private:
  static double wrapLon(double lon);
  static double clampLat(double lat);
  static double shortestAngleDelta(double fromDeg, double toDeg);

  double targetLatDeg_ = 22.5;
  double targetLonDeg_ = 79.0;
  double orbitYawDeg_ = 0.0;
  double orbitPitchDeg_ = 14.0;
  double distanceUnits_ = 2.65;
  double velYawDeg_ = 0.0;
  double velPitchDeg_ = 0.0;

  bool animating_ = false;
  double animElapsed_ = 0.0;
  double animDuration_ = 0.8;
  double startLat_ = 22.5;
  double startLon_ = 79.0;
  double startDist_ = 2.65;
  double startYaw_ = 0.0;
  double startPitch_ = 14.0;

  double endLat_ = 22.5;
  double endLon_ = 79.0;
  double endDist_ = 2.65;
  double endYaw_ = 0.0;
  double endPitch_ = 14.0;
};

}  // namespace timetogo::filament_core
