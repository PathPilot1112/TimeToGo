import 'package:flutter/material.dart';
import 'filament_controller.dart';

/// Native GPU Texture host for Google Filament. Never substitutes a WebView or web renderer;
/// if the native Filament binary/SDK isn't linked yet, renders explicit native error diagnostics.
class FilamentGlobeView extends StatefulWidget {
  final FilamentGlobeController controller;
  final FilamentPreferredBackend preferredBackend;

  const FilamentGlobeView({
    super.key,
    required this.controller,
    this.preferredBackend = FilamentPreferredBackend.auto,
  });

  @override
  State<FilamentGlobeView> createState() => _FilamentGlobeViewState();
}

class _FilamentGlobeViewState extends State<FilamentGlobeView> with WidgetsBindingObserver {
  Size _lastSize = Size.zero;
  bool _initRequested = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      widget.controller.pause();
    } else if (state == AppLifecycleState.resumed) {
      widget.controller.resume();
    }
  }

  void _ensureSizeInitialized(BoxConstraints constraints, double dpr) {
    final w = (constraints.maxWidth * dpr).round().clamp(1, 4096);
    final h = (constraints.maxHeight * dpr).round().clamp(1, 4096);
    final next = Size(w.toDouble(), h.toDouble());
    if (!_initRequested) {
      _initRequested = true;
      _lastSize = next;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.controller.initialize(
          widthPx: w,
          heightPx: h,
          backend: widget.preferredBackend,
        );
      });
    } else if (_lastSize != next && widget.controller.isInitialized) {
      _lastSize = next;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.controller.resize(w, h);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.of(context).devicePixelRatio;
    return LayoutBuilder(
      builder: (context, constraints) {
        _ensureSizeInitialized(constraints, dpr);
        final tid = widget.controller.textureId;
        final err = widget.controller.error;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleUpdate: (details) {
            if (details.pointerCount >= 2 && (details.scale - 1.0).abs() > 0.005) {
              widget.controller.zoomScale(details.scale);
            } else {
              widget.controller.orbitDelta(
                details.focalPointDelta.dx * 0.28,
                -details.focalPointDelta.dy * 0.22,
              );
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (tid != null)
                Texture(textureId: tid, filterQuality: FilterQuality.medium)
              else
                Container(color: const Color(0xFF040A17)),
              if (err != null)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    margin: const EdgeInsets.all(14),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xE60B1220),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: Text(
                      'Native Filament Diagnostic: $err',
                      style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11.5),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
