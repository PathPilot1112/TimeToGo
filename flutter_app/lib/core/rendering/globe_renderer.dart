/// Evaluation registry for native Flutter 3D globe rendering candidates.
///
/// Zero WebView / platform-view embedding is used anywhere in this pipeline.
enum GlobeEngineCandidate {
  /// Single-pass batched Canvas orthographic 3D projection.
  /// - Zero external package dependency or platform views
  /// - Exact geographic coastline alignment (India centered at 22.5°N, 79.0°E)
  /// - Rotates all 100+ aircraft silhouettes by true heading in one Canvas pass
  /// - Zero Flutter widgets created per aircraft
  nativeBatchedCanvas,

  /// `flutter_earth_globe: ^2.3.0` (pure Dart + vector_math, SDK >=3.7.0)
  /// API inspected:
  ///   - `FlutterEarthGlobeController` (`surface`, `background`, `focusOnCoordinates`,
  ///     `isBackgroundFollowingSphereRotation`, `changeSphereStyle`, `addPoint`, `addPointConnection`)
  ///   - `Point` renders circular dots via `PointStyle` (not heading-rotated silhouettes)
  ///   - `labelBuilder` spawns a Flutter widget per visible label (avoid for 100+ planes)
  ///   - Recommended when needing day/night texture blending or satellite orbits.
  flutterEarthGlobe,

  /// `flutter_globe_3d` (GPU Fragment Shader `.frag` alternative)
  /// API inspected:
  ///   - `EarthController` + `FlutterGlobe3D`
  ///   - Requires bundled `.frag` shader + equirectangular Earth texture asset
  ///   - Offloads sphere texturing & shading completely to GPU fragment shader.
  flutterGlobe3DShader,

  /// `three_js: ^0.3.1` (`InstancedMesh` support with typed arrays)
  /// Evaluated ONLY for zoomed-in 3D aircraft models (single draw-call instancing),
  /// not as the full-screen global map layer.
  threeJsAircraftLod,
}

class GlobeEngineMetadata {
  final GlobeEngineCandidate candidate;
  final String displayName;
  final String summary;
  final bool usesWebView;
  final bool supportsInstancedHeadings;
  final bool activeInPhase1;

  const GlobeEngineMetadata({
    required this.candidate,
    required this.displayName,
    required this.summary,
    this.usesWebView = false,
    required this.supportsInstancedHeadings,
    required this.activeInPhase1,
  });

  static const List<GlobeEngineMetadata> evaluated = [
    GlobeEngineMetadata(
      candidate: GlobeEngineCandidate.nativeBatchedCanvas,
      displayName: 'Native Batched Canvas (Active)',
      summary: 'Single-pass orthographic 3D sphere, Rayleigh rim glow, great-circle arcs, and heading-rotated aircraft with zero per-aircraft widgets.',
      supportsInstancedHeadings: true,
      activeInPhase1: true,
    ),
    GlobeEngineMetadata(
      candidate: GlobeEngineCandidate.flutterEarthGlobe,
      displayName: 'flutter_earth_globe ^2.3.0',
      summary: 'Pure Dart sphere with SphereStyle, day/night textures, and PointConnection arcs. Point markers are circular unless wrapped in custom widgets.',
      supportsInstancedHeadings: false,
      activeInPhase1: false,
    ),
    GlobeEngineMetadata(
      candidate: GlobeEngineCandidate.flutterGlobe3DShader,
      displayName: 'flutter_globe_3d (.frag)',
      summary: 'Fragment-shader Earth sphere ideal for GPU-bound lighting; needs bundled .frag shader + 2:1 equirectangular texture.',
      supportsInstancedHeadings: false,
      activeInPhase1: false,
    ),
    GlobeEngineMetadata(
      candidate: GlobeEngineCandidate.threeJsAircraftLod,
      displayName: 'three_js ^0.3.1 (LOD only)',
      summary: 'Provides InstancedMesh with typed arrays for single-draw-call 3D aircraft models when zoomed into an airport or aircraft.',
      supportsInstancedHeadings: true,
      activeInPhase1: false,
    ),
  ];
}
