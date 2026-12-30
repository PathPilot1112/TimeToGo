import 'dart:io' show ProcessInfo;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

@immutable
class FrameBenchmarkSnapshot {
  final double fps;
  final double avgBuildMs;
  final double p95BuildMs;
  final double avgRasterMs;
  final double p95RasterMs;
  final int totalFrames;
  final int jankFrames16ms;
  final double? rssMemoryMb;

  const FrameBenchmarkSnapshot({
    this.fps = 0,
    this.avgBuildMs = 0,
    this.p95BuildMs = 0,
    this.avgRasterMs = 0,
    this.p95RasterMs = 0,
    this.totalFrames = 0,
    this.jankFrames16ms = 0,
    this.rssMemoryMb,
  });

  bool get hasMeasurements => totalFrames > 0;
}

/// Captures real Flutter frame timings via `SchedulerBinding.addTimingsCallback`
/// for honest profile-mode benchmarking on physical Android/iOS hardware.
class FrameTimingsMonitor {
  static const int _maxWindow = 120;
  final List<double> _buildMs = <double>[];
  final List<double> _rasterMs = <double>[];
  final List<double> _totalMs = <double>[];
  int _totalFrames = 0;
  int _jankFrames = 0;
  bool _running = false;

  final ValueNotifier<FrameBenchmarkSnapshot> snapshot =
      ValueNotifier<FrameBenchmarkSnapshot>(const FrameBenchmarkSnapshot());

  void start() {
    if (_running) return;
    _running = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  void stop() {
    if (!_running) return;
    _running = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void reset() {
    _buildMs.clear();
    _rasterMs.clear();
    _totalMs.clear();
    _totalFrames = 0;
    _jankFrames = 0;
    snapshot.value = const FrameBenchmarkSnapshot();
  }

  void _onTimings(List<FrameTiming> timings) {
    if (timings.isEmpty) return;
    for (final t in timings) {
      final b = t.buildDuration.inMicroseconds / 1000.0;
      final r = t.rasterDuration.inMicroseconds / 1000.0;
      final tot = t.totalSpan.inMicroseconds / 1000.0;
      _buildMs.add(b);
      _rasterMs.add(r);
      _totalMs.add(tot);
      if (_buildMs.length > _maxWindow) _buildMs.removeAt(0);
      if (_rasterMs.length > _maxWindow) _rasterMs.removeAt(0);
      if (_totalMs.length > _maxWindow) _totalMs.removeAt(0);
      _totalFrames += 1;
      if (b > 16.6 || r > 16.6) _jankFrames += 1;
    }

    double? rssMb;
    if (!kIsWeb) {
      try {
        rssMb = ProcessInfo.currentRss / (1024 * 1024);
      } catch (_) {
        rssMb = null;
      }
    }

    final avgTot = _avg(_totalMs);
    snapshot.value = FrameBenchmarkSnapshot(
      fps: avgTot > 0 ? (1000.0 / avgTot).clamp(1.0, 144.0) : 0,
      avgBuildMs: _avg(_buildMs),
      p95BuildMs: _p95(_buildMs),
      avgRasterMs: _avg(_rasterMs),
      p95RasterMs: _p95(_rasterMs),
      totalFrames: _totalFrames,
      jankFrames16ms: _jankFrames,
      rssMemoryMb: rssMb,
    );
  }

  double _avg(List<double> values) {
    if (values.isEmpty) return 0;
    double sum = 0;
    for (final v in values) {
      sum += v;
    }
    return sum / values.length;
  }

  double _p95(List<double> values) {
    if (values.isEmpty) return 0;
    final sorted = List<double>.of(values)..sort();
    final idx = ((sorted.length - 1) * 0.95).round();
    return sorted[idx];
  }

  void dispose() {
    stop();
    snapshot.dispose();
  }
}
