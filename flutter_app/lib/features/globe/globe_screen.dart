import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../core/rendering/frame_timings_monitor.dart';
import '../../core/rendering/globe_renderer.dart';
import '../../core/rendering/native_earth_globe_painter.dart';
import 'globe_controller.dart';

/// Phase 1 high-performance native Flutter 3D Earth Globe screen.
///
/// Architectural highlights:
///   - Zero WebView / platform views
///   - Zero external API calls in Phase 1 (100 deterministic test aircraft)
///   - Camera initially centered over India (22.5°N, 79.0°E)
///   - Zero per-aircraft Flutter widgets; single-pass batched Canvas rendering
///   - Frame ticks repaint only the [RepaintBoundary] Canvas layer
///   - Automatically pauses ticker when the app enters the background
class GlobeScreen extends StatefulWidget {
  const GlobeScreen({super.key});

  @override
  State<GlobeScreen> createState() => _GlobeScreenState();
}

class _GlobeScreenState extends State<GlobeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GlobeController _controller = GlobeController();
  late final Ticker _ticker;
  late final NativeEarthGlobePainter _painter;
  Duration? _lastElapsed;
  Size _viewportSize = Size.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _painter = NativeEarthGlobePainter(
      camera: _controller.camera,
      aircraft: _controller.aircraft,
      airports: _controller.airports,
      selectedAircraftId: _controller.selectedAircraftId,
      showRoutes: _controller.showRoutes,
      showClouds: _controller.showClouds,
      animPhase: _controller.animPhase,
      cameraGetter: () => _controller.camera,
      aircraftGetter: () => _controller.aircraft,
      selectedIdGetter: () => _controller.selectedAircraftId,
      showRoutesGetter: () => _controller.showRoutes,
      showCloudsGetter: () => _controller.showClouds,
      animPhaseGetter: () => _controller.animPhase,
      repaint: _controller.frameNotifier,
    );
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    if (prev == null) return;
    final dt = (elapsed - prev).inMicroseconds / 1000000.0;
    _controller.tick(dt);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    _controller.setAppActive(active);
    if (active) {
      _lastElapsed = null;
      if (!_ticker.isActive) _ticker.start();
    } else {
      if (_ticker.isActive) _ticker.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleTapUp(TapUpDetails details) {
    if (_viewportSize.isEmpty) return;
    final proj = GlobeProjection(size: _viewportSize, camera: _controller.camera);
    final hit = proj.pickAircraftAt(
      details.localPosition,
      _controller.aircraft,
      hitRadius: 28.0,
    );
    if (hit == null) {
      _controller.selectAircraft(null);
      return;
    }
    _controller.selectAircraft(hit, recenter: false);
    _showAircraftBottomSheet(hit.id);
  }

  void _showAircraftBottomSheet(String aircraftId) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return ListenableBuilder(
          listenable: Listenable.merge([_controller, _controller.frameNotifier]),
          builder: (_, __) {
            final ac = _controller.aircraft.firstWhere(
              (a) => a.id == aircraftId,
              orElse: () => _controller.aircraft.first,
            );
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFF475569),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0EA5E9).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Icon(Icons.flight, color: Color(0xFF38BDF8)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    ac.callsign,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF334155),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      ac.typeCode,
                                      style: const TextStyle(
                                        color: Color(0xFFE2E8F0),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${ac.airline} • ${ac.registration}',
                                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        if (ac.isTestData)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFFBBF24).withValues(alpha: 0.5),
                              ),
                            ),
                            child: const Text(
                              'Phase 1 Test',
                              style: TextStyle(
                                color: Color(0xFFFCD34D),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Route card
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ac.originIata,
                                  style: const TextStyle(
                                    color: Color(0xFF34D399),
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  ac.originCity,
                                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${(ac.routeProgress * 100).round()}%',
                                  style: const TextStyle(
                                    color: Color(0xFF38BDF8),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: ac.routeProgress.clamp(0.0, 1.0),
                                    minHeight: 4,
                                    backgroundColor: const Color(0xFF334155),
                                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  ac.destIata,
                                  style: const TextStyle(
                                    color: Color(0xFFFBBF24),
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  ac.destCity,
                                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      ac.aircraftModel,
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _TelemetryTile(label: 'ALTITUDE', value: '${ac.altitudeFt.round()} ft'),
                        const SizedBox(width: 8),
                        _TelemetryTile(label: 'SPEED', value: '${ac.groundSpeedKts.round()} kts'),
                        const SizedBox(width: 8),
                        _TelemetryTile(label: 'HEADING', value: '${ac.headingDeg.round().toString().padLeft(3, '0')}°'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _TelemetryTile(
                          label: 'VERT SPEED',
                          value: '${ac.verticalSpeedFpm >= 0 ? '+' : ''}${ac.verticalSpeedFpm.round()} fpm',
                        ),
                        const SizedBox(width: 8),
                        _TelemetryTile(label: 'SQUAWK', value: ac.squawk),
                        const SizedBox(width: 8),
                        _TelemetryTile(
                          label: 'POSITION',
                          value: '${ac.latitude.toStringAsFixed(1)}, ${ac.longitude.toStringAsFixed(1)}',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              _controller.toggleFollowSelected();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: _controller.followSelected
                                  ? const Color(0xFF0EA5E9)
                                  : const Color(0xFF1E293B),
                              foregroundColor: Colors.white,
                            ),
                            icon: Icon(
                              _controller.followSelected ? Icons.gps_fixed : Icons.my_location,
                              size: 18,
                            ),
                            label: Text(_controller.followSelected ? 'Following' : 'Follow Camera'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            _controller.animateTo(
                              ac.latitude,
                              ac.longitude,
                              zoom: 1.9,
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFE2E8F0),
                            side: const BorderSide(color: Color(0xFF475569)),
                          ),
                          icon: const Icon(Icons.center_focus_strong, size: 18),
                          label: const Text('Center'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showEngineEvaluationSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Globe Engine Evaluation (Zero WebView)',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ...GlobeEngineMetadata.evaluated.map(
                (meta) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: meta.activeInPhase1
                        ? const Color(0xFF0EA5E9).withValues(alpha: 0.16)
                        : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: meta.activeInPhase1
                          ? const Color(0xFF38BDF8)
                          : const Color(0xFF334155),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              meta.displayName,
                              style: TextStyle(
                                color: meta.activeInPhase1 ? const Color(0xFF7DD3FC) : Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (meta.activeInPhase1)
                            const Icon(Icons.check_circle, color: Color(0xFF38BDF8), size: 16),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        meta.summary,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF020408),
      child: LayoutBuilder(
        builder: (context, constraints) {
          _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: [
              // Isolated RepaintBoundary: frame ticks never rebuild parent chrome.
              RepaintBoundary(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: _handleTapUp,
                  onDoubleTap: _controller.focusOnIndia,
                  onScaleStart: _controller.onScaleStart,
                  onScaleUpdate: (d) => _controller.onScaleUpdate(d, _viewportSize),
                  onScaleEnd: _controller.onScaleEnd,
                  child: CustomPaint(
                    painter: _painter,
                    isComplex: true,
                    willChange: true,
                  ),
                ),
              ),

              // Minimal top-left header
              Positioned(
                top: 12,
                left: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '3D Earth Globe',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'India 22.5°N, 79.0°E • ${_controller.aircraft.length} test flights',
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),

              // Compact right-side controls rebuilt only on discrete toggle changes
              Positioned(
                top: 12,
                right: 14,
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (_, __) => Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _ControlButton(
                        icon: Icons.public,
                        tooltip: 'Focus India',
                        onTap: _controller.focusOnIndia,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: _controller.isPaused ? Icons.play_arrow : Icons.pause,
                        tooltip: _controller.isPaused ? 'Resume' : 'Pause',
                        active: !_controller.isPaused,
                        onTap: _controller.togglePaused,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.alt_route,
                        tooltip: 'Great-circle routes',
                        active: _controller.showRoutes,
                        onTap: _controller.toggleRoutes,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.cloud_outlined,
                        tooltip: 'Clouds',
                        active: _controller.showClouds,
                        onTap: _controller.toggleClouds,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.speed,
                        tooltip: 'Profile timings overlay',
                        active: _controller.showBenchmark,
                        onTap: _controller.toggleBenchmark,
                      ),
                      const SizedBox(height: 8),
                      _ControlButton(
                        icon: Icons.layers_outlined,
                        tooltip: 'Engine evaluation',
                        onTap: _showEngineEvaluationSheet,
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom-left real FrameTimings overlay (only visible when toggled on)
              Positioned(
                left: 14,
                bottom: 14,
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (_, __) {
                    if (!_controller.showBenchmark) return const SizedBox.shrink();
                    return ValueListenableBuilder<FrameBenchmarkSnapshot>(
                      valueListenable: _controller.timingsMonitor.snapshot,
                      builder: (_, snap, __) => _BenchmarkCard(snapshot: snap),
                    );
                  },
                ),
              ),

              // Zoom +/- controls at bottom-right
              Positioned(
                right: 14,
                bottom: 14,
                child: Column(
                  children: [
                    _ControlButton(
                      icon: Icons.add,
                      tooltip: 'Zoom in',
                      onTap: () => _controller.zoomByFactor(1.22),
                    ),
                    const SizedBox(height: 8),
                    _ControlButton(
                      icon: Icons.remove,
                      tooltip: 'Zoom out',
                      onTap: () => _controller.zoomByFactor(0.82),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  const _ControlButton({
    required this.icon,
    required this.tooltip,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? const Color(0xFF0EA5E9).withValues(alpha: 0.28)
            : const Color(0xFF0F172A).withValues(alpha: 0.80),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(
            color: active ? const Color(0xFF38BDF8) : const Color(0xFF334155),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(
              icon,
              size: 20,
              color: active ? const Color(0xFF7DD3FC) : const Color(0xFFE2E8F0),
            ),
          ),
        ),
      ),
    );
  }
}

class _TelemetryTile extends StatelessWidget {
  final String label;
  final String value;

  const _TelemetryTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _BenchmarkCard extends StatelessWidget {
  final FrameBenchmarkSnapshot snapshot;

  const _BenchmarkCard({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'LIVE FRAME TIMINGS',
            style: TextStyle(
              color: Color(0xFF38BDF8),
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          if (!snapshot.hasMeasurements)
            const Text(
              'Waiting for device frames…\nRun in --profile mode to measure.',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
            )
          else ...[
            Text(
              'FPS ${snapshot.fps.toStringAsFixed(1)}  •  Frames ${snapshot.totalFrames}  •  >16.6ms ${snapshot.jankFrames16ms}',
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
            ),
            Text(
              'Build ${snapshot.avgBuildMs.toStringAsFixed(1)}ms (p95 ${snapshot.p95BuildMs.toStringAsFixed(1)})  •  Raster ${snapshot.avgRasterMs.toStringAsFixed(1)}ms (p95 ${snapshot.p95RasterMs.toStringAsFixed(1)})',
              style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 10.5),
            ),
            if (snapshot.rssMemoryMb != null)
              Text(
                'RSS Memory ${snapshot.rssMemoryMb!.toStringAsFixed(1)} MB',
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10.5),
              ),
          ],
        ],
      ),
    );
  }
}
