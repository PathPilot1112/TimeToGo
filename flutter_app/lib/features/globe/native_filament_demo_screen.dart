import 'dart:async';
import 'package:flutter/material.dart';
import 'package:timetogo_filament/timetogo_filament.dart';
import '../../models/globe_aircraft.dart';

/// Demonstration & device benchmark host for the native C++ Google Filament
/// 3D rendering plugin (`timetogo_filament`). Never falls back to a WebView.
class NativeFilamentDemoScreen extends StatefulWidget {
  final List<GlobeAircraft> liveAircraft;

  const NativeFilamentDemoScreen({
    super.key,
    required this.liveAircraft,
  });

  @override
  State<NativeFilamentDemoScreen> createState() => _NativeFilamentDemoScreenState();
}

class _NativeFilamentDemoScreenState extends State<NativeFilamentDemoScreen> {
  final FilamentGlobeController _controller = FilamentGlobeController();
  FilamentPreferredBackend _backend = FilamentPreferredBackend.auto;
  FilamentBenchmarkStats? _stats;
  Timer? _statsTimer;
  bool _stress5k = false;

  @override
  void initState() {
    super.initState();
    _statsTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      _syncInstances();
      final s = _controller.readBenchmarkStats();
      if (s != null) {
        setState(() => _stats = s);
      }
    });
  }

  @override
  void dispose() {
    _statsTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _syncInstances() {
    if (!_controller.isNativeLinked) return;
    final out = <FilamentAircraftInput>[
      for (final ac in widget.liveAircraft)
        FilamentAircraftInput(
          icao24: ac.id,
          latDeg: ac.latitude,
          lonDeg: ac.longitude,
          altMeters: ac.altitudeFt * 0.3048,
          headingDeg: ac.headingDeg,
          scale: 1.0,
          colorArgb: 0xFF38BDF8,
          visible: true,
        ),
    ];

    if (_stress5k) {
      final baseCount = out.length;
      final needed = 5000 - baseCount;
      for (var i = 0; i < needed; i++) {
        final angle = i * 0.1375;
        final lat = -62.0 + ((i * 19) % 124);
        final lon = -180.0 + ((i * 29) % 360);
        out.add(
          FilamentAircraftInput(
            icao24: 'BM${i.toString().padLeft(4, '0')}',
            latDeg: lat.toDouble(),
            lonDeg: lon.toDouble(),
            altMeters: 10500.0,
            headingDeg: (angle * 57.3) % 360.0,
            scale: 0.9,
            colorArgb: 0xFF22D3EE,
            visible: true,
          ),
        );
      }
    }
    _controller.uploadAircraftInstances(out);
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return Scaffold(
      backgroundColor: const Color(0xFF040A17),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: const Text(
          'Native Filament C++ 3D Core',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => _stress5k = !_stress5k);
              _syncInstances();
            },
            child: Text(
              _stress5k ? '5k Inst: ON' : '5k Inst: OFF',
              style: TextStyle(
                color: _stress5k ? const Color(0xFF34D399) : const Color(0xFF94A3B8),
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          FilamentGlobeView(
            controller: _controller,
            preferredBackend: _backend,
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _HubFlyChip(
                  label: 'Delhi DEL',
                  onTap: () => _controller.flyTo(latDeg: 28.5562, lonDeg: 77.1000, distanceUnits: 1.38),
                ),
                _HubFlyChip(
                  label: 'London LHR',
                  onTap: () => _controller.flyTo(latDeg: 51.4700, lonDeg: -0.4543, distanceUnits: 1.38),
                ),
                _HubFlyChip(
                  label: 'Dubai DXB',
                  onTap: () => _controller.flyTo(latDeg: 25.2532, lonDeg: 55.3657, distanceUnits: 1.38),
                ),
                _HubFlyChip(
                  label: 'Orbit Reset',
                  onTap: () => _controller.flyTo(latDeg: 22.5, lonDeg: 79.0, distanceUnits: 2.65, yawDeg: 0, pitchDeg: 18),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 84,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xE00F172A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF334155)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'FILAMENT ENGINE BENCHMARK (${_backend.label})',
                    style: const TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (s == null)
                    const Text(
                      'Waiting for native C++ FFI stats…',
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11.5),
                    )
                  else
                    Text(
                      'Filament Linked: ${s.filamentLinked ? "YES" : "NO (SDK missing)"}  •  '
                      'FPS: ${s.fps.toStringAsFixed(1)}  •  '
                      'Avg: ${s.avgFrameMs.toStringAsFixed(2)}ms  •  '
                      'P95: ${s.p95FrameMs.toStringAsFixed(2)}ms  •  '
                      'Instances: ${s.renderedInstances}  •  '
                      'Airports: ${s.mountedAirports}',
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HubFlyChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _HubFlyChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xCC0F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFF334155)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
