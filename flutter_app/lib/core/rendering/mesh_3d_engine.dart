import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../data/top_airports_3d.dart';

/// Immutable 3D vector helper.
class V3 {
  final double x;
  final double y;
  final double z;

  const V3(this.x, this.y, this.z);

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double s) => V3(x * s, y * s, z * s);

  double dot(V3 o) => x * o.x + y * o.y + z * o.z;

  V3 cross(V3 o) => V3(
        y * o.z - z * o.y,
        z * o.x - x * o.z,
        x * o.y - y * o.x,
      );

  double get length => math.sqrt(x * x + y * y + z * z);

  V3 normalized() {
    final len = length;
    if (len < 1e-8) return const V3(0, 1, 0);
    return V3(x / len, y / len, z / len);
  }

  V3 rotateY(double rad) {
    final c = math.cos(rad);
    final s = math.sin(rad);
    return V3(x * c - z * s, y, x * s + z * c);
  }

  V3 rotateX(double rad) {
    final c = math.cos(rad);
    final s = math.sin(rad);
    return V3(x, y * c - z * s, y * s + z * c);
  }

  V3 rotateZ(double rad) {
    final c = math.cos(rad);
    final s = math.sin(rad);
    return V3(x * c - y * s, x * s + y * c, z);
  }
}

/// Level of geometry subdivision for 3D aircraft meshes.
enum MeshDetail { high, medium, low }

/// Single triangle in world/local 3D space.
class Tri3D {
  final V3 v0;
  final V3 v1;
  final V3 v2;
  final Color color;
  final bool unlit;
  final bool doubleSided;
  final double shininess;
  final Color? strokeColor;

  const Tri3D(
    this.v0,
    this.v1,
    this.v2,
    this.color, {
    this.unlit = false,
    this.doubleSided = false,
    this.shininess = 0.22,
    this.strokeColor,
  });
}

/// Container of triangles with ergonomic procedural geometry primitives.
class Mesh3D {
  final List<Tri3D> tris = <Tri3D>[];

  void addAll(Iterable<Tri3D> items) => tris.addAll(items);

  /// Adds a triangle whose winding is automatically oriented along [hintOut] if given.
  void addTri(
    V3 a,
    V3 b,
    V3 c,
    Color color, {
    V3? hintOut,
    bool unlit = false,
    bool doubleSided = false,
    double shininess = 0.22,
    Color? strokeColor,
  }) {
    if (hintOut != null) {
      final n = (b - a).cross(c - a);
      if (n.dot(hintOut) < 0) {
        tris.add(Tri3D(a, c, b, color,
            unlit: unlit, doubleSided: doubleSided, shininess: shininess, strokeColor: strokeColor));
        return;
      }
    }
    tris.add(Tri3D(a, b, c, color,
        unlit: unlit, doubleSided: doubleSided, shininess: shininess, strokeColor: strokeColor));
  }

  /// Adds a quad (two triangles) with optional outward normal auto-orientation.
  void addQuad(
    V3 a,
    V3 b,
    V3 c,
    V3 d,
    Color color, {
    V3? hintOut,
    bool unlit = false,
    bool doubleSided = false,
    double shininess = 0.22,
    Color? strokeColor,
  }) {
    addTri(a, b, c, color,
        hintOut: hintOut, unlit: unlit, doubleSided: doubleSided, shininess: shininess, strokeColor: strokeColor);
    addTri(a, c, d, color,
        hintOut: hintOut, unlit: unlit, doubleSided: doubleSided, shininess: shininess, strokeColor: strokeColor);
  }

  /// Appends another mesh transformed by local translation & Y/X/Z Euler angles.
  void addMesh(
    Mesh3D child, {
    V3 offset = const V3(0, 0, 0),
    double rotX = 0,
    double rotY = 0,
    double rotZ = 0,
    V3 scale = const V3(1, 1, 1),
  }) {
    final hasScale = scale.x != 1 || scale.y != 1 || scale.z != 1;
    final hasRot = rotX != 0 || rotY != 0 || rotZ != 0;
    V3 xform(V3 p) {
      var q = hasScale ? V3(p.x * scale.x, p.y * scale.y, p.z * scale.z) : p;
      if (hasRot) {
        if (rotZ != 0) q = q.rotateZ(rotZ);
        if (rotX != 0) q = q.rotateX(rotX);
        if (rotY != 0) q = q.rotateY(rotY);
      }
      return q + offset;
    }

    final mirrorFlip = (scale.x * scale.y * scale.z) < 0;
    for (final t in child.tris) {
      final a = xform(t.v0);
      final b = xform(t.v1);
      final c = xform(t.v2);
      if (mirrorFlip) {
        tris.add(Tri3D(a, c, b, t.color,
            unlit: t.unlit, doubleSided: t.doubleSided, shininess: t.shininess, strokeColor: t.strokeColor));
      } else {
        tris.add(Tri3D(a, b, c, t.color,
            unlit: t.unlit, doubleSided: t.doubleSided, shininess: t.shininess, strokeColor: t.strokeColor));
      }
    }
  }

  /// Outward-wound solid axis-aligned (or rotated) box centered at (cx, cy, cz).
  void addBox(
    double cx,
    double cy,
    double cz,
    double w,
    double h,
    double d,
    Color color, {
    Color? topColor,
    Color? sideColor,
    Color? frontColor,
    double rotX = 0,
    double rotY = 0,
    double rotZ = 0,
    double shininess = 0.16,
    bool unlit = false,
  }) {
    final hw = w * 0.5;
    final hh = h * 0.5;
    final hd = d * 0.5;
    V3 pt(double lx, double ly, double lz) {
      var v = V3(lx, ly, lz);
      if (rotZ != 0) v = v.rotateZ(rotZ);
      if (rotX != 0) v = v.rotateX(rotX);
      if (rotY != 0) v = v.rotateY(rotY);
      return V3(cx + v.x, cy + v.y, cz + v.z);
    }

    final p000 = pt(-hw, -hh, -hd);
    final p100 = pt(hw, -hh, -hd);
    final p110 = pt(hw, hh, -hd);
    final p010 = pt(-hw, hh, -hd);
    final p001 = pt(-hw, -hh, hd);
    final p101 = pt(hw, -hh, hd);
    final p111 = pt(hw, hh, hd);
    final p011 = pt(-hw, hh, hd);

    final cTop = topColor ?? color;
    final cSide = sideColor ?? color;
    final cFront = frontColor ?? cSide;

    addQuad(p011, p111, p110, p010, cTop, shininess: shininess, unlit: unlit); // +Y top
    addQuad(p000, p100, p101, p001, cSide, shininess: shininess, unlit: unlit); // -Y bottom
    addQuad(p010, p110, p100, p000, cFront, shininess: shininess, unlit: unlit); // -Z front
    addQuad(p001, p101, p111, p011, cFront, shininess: shininess, unlit: unlit); // +Z back
    addQuad(p101, p100, p110, p111, cSide, shininess: shininess, unlit: unlit); // +X right
    addQuad(p000, p001, p011, p010, cSide, shininess: shininess, unlit: unlit); // -X left
  }

  /// Tapered cylinder / cone along Y axis, optionally rotated and offset.
  void addCylinderY(
    double cx,
    double cy,
    double cz,
    double rTop,
    double rBot,
    double height,
    Color color, {
    int segs = 14,
    bool openEnded = false,
    double rotX = 0,
    double rotY = 0,
    double rotZ = 0,
    double shininess = 0.25,
    bool unlit = false,
  }) {
    final hh = height * 0.5;
    V3 pt(double lx, double ly, double lz) {
      var v = V3(lx, ly, lz);
      if (rotZ != 0) v = v.rotateZ(rotZ);
      if (rotX != 0) v = v.rotateX(rotX);
      if (rotY != 0) v = v.rotateY(rotY);
      return V3(cx + v.x, cy + v.y, cz + v.z);
    }

    final topRing = <V3>[];
    final botRing = <V3>[];
    for (int i = 0; i < segs; i++) {
      final a = (i / segs) * math.pi * 2;
      final ca = math.cos(a);
      final sa = math.sin(a);
      topRing.add(pt(ca * rTop, hh, sa * rTop));
      botRing.add(pt(ca * rBot, -hh, sa * rBot));
    }

    final center = V3(cx, cy, cz);
    for (int i = 0; i < segs; i++) {
      final next = (i + 1) % segs;
      final mid = (topRing[i] + topRing[next] + botRing[i] + botRing[next]) * 0.25 - center;
      addQuad(botRing[i], botRing[next], topRing[next], topRing[i], color,
          hintOut: mid, shininess: shininess, unlit: unlit);
    }

    if (!openEnded) {
      if (rTop > 1e-4) {
        final topC = pt(0, hh, 0);
        final topUp = pt(0, hh + 1, 0) - topC;
        for (int i = 0; i < segs; i++) {
          final next = (i + 1) % segs;
          addTri(topC, topRing[next], topRing[i], color,
              hintOut: topUp, shininess: shininess, unlit: unlit);
        }
      }
      if (rBot > 1e-4) {
        final botC = pt(0, -hh, 0);
        final botDown = pt(0, -hh - 1, 0) - botC;
        for (int i = 0; i < segs; i++) {
          final next = (i + 1) % segs;
          addTri(botC, botRing[i], botRing[next], color,
              hintOut: botDown, shininess: shininess, unlit: unlit);
        }
      }
    }
  }

  /// Tapered cylinder / cone along Z axis (nose-tail alignment).
  void addCylinderZ(
    double cx,
    double cy,
    double cz,
    double rFront,
    double rBack,
    double length,
    Color color, {
    int segs = 14,
    bool openEnded = false,
    double shininess = 0.25,
    bool unlit = false,
  }) {
    addCylinderY(
      cx,
      cy,
      cz,
      rBack,
      rFront,
      length,
      color,
      segs: segs,
      openEnded: openEnded,
      rotX: math.pi / 2,
      shininess: shininess,
      unlit: unlit,
    );
  }

  /// Lathe solid around the Y axis from profile pairs `(radius, y)`.
  void addLatheY(
    double cx,
    double cy,
    double cz,
    List<(double r, double y)> profile,
    Color color, {
    int segs = 18,
    bool capEnds = false,
    double rotX = 0,
    double rotY = 0,
    double rotZ = 0,
    double shininess = 0.28,
    bool unlit = false,
  }) {
    if (profile.length < 2) return;
    V3 pt(double lx, double ly, double lz) {
      var v = V3(lx, ly, lz);
      if (rotZ != 0) v = v.rotateZ(rotZ);
      if (rotX != 0) v = v.rotateX(rotX);
      if (rotY != 0) v = v.rotateY(rotY);
      return V3(cx + v.x, cy + v.y, cz + v.z);
    }

    final rings = <List<V3>>[];
    for (final p in profile) {
      final ring = <V3>[];
      for (int i = 0; i < segs; i++) {
        final a = (i / segs) * math.pi * 2;
        ring.add(pt(math.cos(a) * p.$1, p.$2, math.sin(a) * p.$1));
      }
      rings.add(ring);
    }

    for (int s = 0; s < rings.length - 1; s++) {
      final r0 = rings[s];
      final r1 = rings[s + 1];
      final yMid = (profile[s].$2 + profile[s + 1].$2) * 0.5;
      final ringCenter = pt(0, yMid, 0);
      for (int i = 0; i < segs; i++) {
        final next = (i + 1) % segs;
        final outHint = (r0[i] + r0[next] + r1[i] + r1[next]) * 0.25 - ringCenter;
        addQuad(r0[i], r0[next], r1[next], r1[i], color,
            hintOut: outHint, shininess: shininess, unlit: unlit);
      }
    }

    if (capEnds) {
      final firstR = profile.first;
      if (firstR.$1 > 1e-4) {
        final c0 = pt(0, firstR.$2, 0);
        final hint = pt(0, firstR.$2 - 1, 0) - c0;
        for (int i = 0; i < segs; i++) {
          final next = (i + 1) % segs;
          addTri(c0, rings.first[i], rings.first[next], color,
              hintOut: hint, shininess: shininess, unlit: unlit);
        }
      }
      final lastR = profile.last;
      if (lastR.$1 > 1e-4) {
        final c1 = pt(0, lastR.$2, 0);
        final hint = pt(0, lastR.$2 + 1, 0) - c1;
        for (int i = 0; i < segs; i++) {
          final next = (i + 1) % segs;
          addTri(c1, rings.last[next], rings.last[i], color,
              hintOut: hint, shininess: shininess, unlit: unlit);
        }
      }
    }
  }

  /// Ellipsoid/sphere at (cx, cy, cz) with radii (rx, ry, rz).
  void addEllipsoid(
    double cx,
    double cy,
    double cz,
    double rx,
    double ry,
    double rz,
    Color color, {
    int latSegs = 8,
    int lonSegs = 12,
    double shininess = 0.25,
    bool unlit = false,
  }) {
    final rings = <List<V3>>[];
    for (int i = 0; i <= latSegs; i++) {
      final phi = (i / latSegs) * math.pi;
      final sinP = math.sin(phi);
      final cosP = math.cos(phi);
      final ring = <V3>[];
      for (int j = 0; j < lonSegs; j++) {
        final theta = (j / lonSegs) * math.pi * 2;
        ring.add(V3(
          cx + rx * sinP * math.cos(theta),
          cy + ry * cosP,
          cz + rz * sinP * math.sin(theta),
        ));
      }
      rings.add(ring);
    }

    final center = V3(cx, cy, cz);
    for (int i = 0; i < latSegs; i++) {
      final r0 = rings[i];
      final r1 = rings[i + 1];
      for (int j = 0; j < lonSegs; j++) {
        final next = (j + 1) % lonSegs;
        if (i == 0) {
          final hint = (r0[j] + r1[j] + r1[next]) * (1 / 3) - center;
          addTri(r0[j], r1[j], r1[next], color,
              hintOut: hint, shininess: shininess, unlit: unlit);
        } else if (i == latSegs - 1) {
          final hint = (r0[j] + r0[next] + r1[j]) * (1 / 3) - center;
          addTri(r0[j], r0[next], r1[j], color,
              hintOut: hint, shininess: shininess, unlit: unlit);
        } else {
          final hint = (r0[j] + r0[next] + r1[j] + r1[next]) * 0.25 - center;
          addQuad(r0[j], r0[next], r1[next], r1[j], color,
              hintOut: hint, shininess: shininess, unlit: unlit);
        }
      }
    }
  }
}

class _ProjectedTri {
  final double depth;
  final Offset p0;
  final Offset p1;
  final Offset p2;
  final Color color;
  final Color? stroke;

  const _ProjectedTri(this.depth, this.p0, this.p1, this.p2, this.color, this.stroke);
}

/// High-FPS pure-Flutter 3D triangle renderer with exact perspective back-face culling,
/// painter's Z-sorting, key-sun + sky-hemisphere + clearcoat specular lighting.
class Scene3DRenderer {
  static final V3 _sunWorld = const V3(0.46, 0.78, -0.42).normalized();
  static final V3 _fillWorld = const V3(-0.62, 0.34, 0.70).normalized();

  /// Renders [mesh] onto [canvas] using right-handed Y-up projection matching
  /// Three.js camera orbit (`yaw`, `pitch`, `camDist`, `focal`, `scale`).
  static void render(
    Canvas canvas, {
    required Mesh3D mesh,
    required Offset center,
    required double scale,
    required double yaw,
    required double pitch,
    double camDist = 18.0,
    double focal = 18.0,
    double ambient = 0.42,
    double seamFixStroke = 0.55,
  }) {
    final cy = math.cos(yaw);
    final sy = math.sin(yaw);
    final cp = math.cos(pitch);
    final sp = math.sin(pitch);

    // Pre-rotate light directions into view space once per frame
    V3 toView(V3 p) {
      final rx = p.x * cy - p.z * sy;
      final rz = p.x * sy + p.z * cy;
      final ry = p.y * cp - rz * sp;
      final tz = p.y * sp + rz * cp;
      return V3(rx, ry, tz);
    }

    final sunView = toView(_sunWorld);
    final visible = <_ProjectedTri>[];

    for (final t in mesh.tris) {
      final v0 = toView(t.v0);
      final v1 = toView(t.v1);
      final v2 = toView(t.v2);

      final d0 = v0.z + camDist;
      final d1 = v1.z + camDist;
      final d2 = v2.z + camDist;
      if (d0 < 0.8 || d1 < 0.8 || d2 < 0.8) continue;

      // View-space face normal
      final nView = (v1 - v0).cross(v2 - v0);
      final nLen = nView.length;
      if (nLen < 1e-10) continue;
      final nViewUnit = V3(nView.x / nLen, nView.y / nLen, nView.z / nLen);

      // Exact perspective vector from centroid to camera at (0, 0, -camDist)
      final mx = (v0.x + v1.x + v2.x) / 3.0;
      final my = (v0.y + v1.y + v2.y) / 3.0;
      final mz = (v0.z + v1.z + v2.z) / 3.0;
      final toCamX = -mx;
      final toCamY = -my;
      final toCamZ = -camDist - mz;
      final dotCam = nViewUnit.x * toCamX + nViewUnit.y * toCamY + nViewUnit.z * toCamZ;

      if (!t.doubleSided && dotCam <= 0) continue;

      final f0 = focal / d0;
      final f1 = focal / d1;
      final f2 = focal / d2;
      final p0 = Offset(center.dx + v0.x * scale * f0, center.dy - v0.y * scale * f0);
      final p1 = Offset(center.dx + v1.x * scale * f1, center.dy - v1.y * scale * f1);
      final p2 = Offset(center.dx + v2.x * scale * f2, center.dy - v2.y * scale * f2);

      final Color lit;
      if (t.unlit) {
        lit = t.color;
      } else {
        // Flip normal if doubleSided triangle is viewed from back
        final flip = (t.doubleSided && dotCam < 0) ? -1.0 : 1.0;
        final wNormal = ((t.v1 - t.v0).cross(t.v2 - t.v0)).normalized() * flip;
        final vn = nViewUnit * flip;
        final ndotl = math.max(0.0, wNormal.dot(_sunWorld));
        final fill = math.max(0.0, wNormal.dot(_fillWorld));
        final hemi = 0.5 + 0.5 * wNormal.y;

        // Specular half-vector highlight in view space
        final toCamLen = math.sqrt(toCamX * toCamX + toCamY * toCamY + toCamZ * toCamZ);
        final vx = toCamX / math.max(1e-5, toCamLen);
        final vy = toCamY / math.max(1e-5, toCamLen);
        final vz = toCamZ / math.max(1e-5, toCamLen);
        final hx = sunView.x + vx;
        final hy = sunView.y + vy;
        final hz = sunView.z + vz;
        final hLen = math.sqrt(hx * hx + hy * hy + hz * hz);
        final ndoth = hLen > 1e-5
            ? math.max(0.0, (vn.x * hx + vn.y * hy + vn.z * hz) / hLen)
            : 0.0;
        final spec = math.pow(ndoth, 18.0) * t.shininess;

        final factor = (ambient + 0.16 * hemi + 0.44 * ndotl + 0.14 * fill).clamp(0.28, 1.12);
        lit = _shadeColor(t.color, factor, spec);
      }

      final avgDepth = (d0 + d1 + d2) / 3.0;
      visible.add(_ProjectedTri(avgDepth, p0, p1, p2, lit, t.strokeColor));
    }

    // Painter's algorithm back-to-front (largest depth first)
    visible.sort((a, b) => b.depth.compareTo(a.depth));

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final seamPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = seamFixStroke
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final path = Path();

    for (final pt in visible) {
      path.reset();
      path.moveTo(pt.p0.dx, pt.p0.dy);
      path.lineTo(pt.p1.dx, pt.p1.dy);
      path.lineTo(pt.p2.dx, pt.p2.dy);
      path.close();

      fillPaint.color = pt.color;
      canvas.drawPath(path, fillPaint);
      if (pt.stroke != null) {
        seamPaint.color = pt.stroke!;
        canvas.drawPath(path, seamPaint);
      } else if (seamFixStroke > 0 && pt.color.a >= 0.99) {
        seamPaint.color = pt.color;
        canvas.drawPath(path, seamPaint);
      }
    }
  }

  static Color _shadeColor(Color base, double factor, double specular) {
    final a = (base.a * 255).round();
    final r = ((base.r * 255.0) * factor + specular * 240.0).clamp(0.0, 255.0).round();
    final g = ((base.g * 255.0) * factor + specular * 244.0).clamp(0.0, 255.0).round();
    final b = ((base.b * 255.0) * factor + specular * 255.0).clamp(0.0, 255.0).round();
    return Color.fromARGB(a, r, g, b);
  }
}

/// Faithful Dart 3D triangle mesh port of `src/components/airport3d/aircraftBuilder.ts`.
/// Builds true sculpted 3D fuselages (B747 hump, A380 double-deck, B777 chisel tailcone,
/// A350 sleek drooping nose), NACA airfoil wings with Yehudi trailing-edge crank & flex,
/// sculpted turbofan intakes + fans + pylons + chevrons, flaps, winglets, and landing gear.
class AircraftMeshBuilder {
  static final Map<String, Mesh3D> _cache = <String, Mesh3D>{};

  static void clearCache() => _cache.clear();

  static Mesh3D getCached({
    required AircraftSpec3D spec,
    required Color fuselageColor,
    required Color tailColor,
    required Color stripeColor,
    Color bellyColor = const Color(0xFFCBD5E1),
    Color? engineColor,
    Color? engineCollar,
    Color? upperFuselage,
    double unitScale = 1.0,
    bool showGear = false,
    bool selected = false,
    MeshDetail detail = MeshDetail.high,
  }) {
    final key = [
      spec.typeCode,
      fuselageColor.toARGB32(),
      tailColor.toARGB32(),
      stripeColor.toARGB32(),
      bellyColor.toARGB32(),
      engineColor?.toARGB32() ?? 0,
      engineCollar?.toARGB32() ?? 0,
      upperFuselage?.toARGB32() ?? 0,
      (unitScale * 1000).round(),
      showGear ? 1 : 0,
      selected ? 1 : 0,
      detail.index,
    ].join('|');

    final existing = _cache[key];
    if (existing != null) return existing;
    if (_cache.length > 260) {
      _cache.remove(_cache.keys.first);
    }
    final built = build(
      spec: spec,
      fuselageColor: fuselageColor,
      tailColor: tailColor,
      stripeColor: stripeColor,
      bellyColor: bellyColor,
      engineColor: engineColor ?? fuselageColor,
      engineCollar: engineCollar,
      upperFuselage: upperFuselage,
      unitScale: unitScale,
      showGear: showGear,
      selected: selected,
      detail: detail,
    );
    _cache[key] = built;
    return built;
  }

  /// Generates cambered NACA 4-digit airfoil loop [(u in 0..1, thicknessFactor)].
  static List<(double, double)> _sampleAirfoil(int steps, double camber) {
    final upper = <(double, double)>[];
    final lower = <(double, double)>[];
    for (int i = 0; i <= steps; i++) {
      final beta = (i / steps) * math.pi;
      final x = 0.5 * (1.0 - math.cos(beta));
      final yt = 5.0 *
          (0.2969 * math.sqrt(math.max(0.0, x)) -
              0.126 * x -
              0.3516 * x * x +
              0.2843 * x * x * x -
              0.1015 * x * x * x * x);
      final yc = camber * math.sin(x * math.pi);
      upper.add((x, yc + yt));
      if (i > 0 && i < steps) lower.add((x, yc - yt * 0.72));
    }
    return [...upper, ...lower.reversed];
  }

  static void _addAirfoilWing(
    Mesh3D mesh, {
    required double offsetY,
    required double offsetZ,
    required double spanHalf,
    required double rootChord,
    required double tipChord,
    required double sweepZ,
    required double rootThick,
    required double tipThick,
    required int side, // -1 port, +1 starboard
    required double dihedralRad,
    double flexAmount = 0,
    double yehudiKink = 0.2,
    double camber = 0.02,
    required Color wingColor,
    required Color lowerWingColor,
    required MeshDetail detail,
  }) {
    final spanStations = detail == MeshDetail.low
        ? const [0.0, 0.34, 1.0]
        : (detail == MeshDetail.medium
            ? const [0.0, 0.22, 0.52, 1.0]
            : const [0.0, 0.14, 0.34, 0.58, 0.80, 1.0]);
    final profile = _sampleAirfoil(detail == MeshDetail.high ? 7 : 4, camber);
    final ringLen = profile.length;

    final rings = <List<V3>>[];
    final centers = <V3>[];
    for (final t in spanStations) {
      final x = side * t * spanHalf;
      final leadZ = offsetZ + sweepZ * t;
      final kinkBoost = t < 0.34 ? 1.0 - t / 0.34 : 0.0;
      final chord =
          rootChord + (tipChord - rootChord) * math.pow(t, 0.92) + rootChord * yehudiKink * kinkBoost * 0.45;
      final thick = rootThick + (tipThick - rootThick) * t;
      final yBase = offsetY + math.sin(dihedralRad) * t * spanHalf + flexAmount * spanHalf * math.pow(t, 2.3);
      centers.add(V3(x, yBase, leadZ + chord * 0.5));

      final ring = <V3>[];
      for (final uv in profile) {
        ring.add(V3(x, yBase + uv.$2 * thick, leadZ + uv.$1 * chord));
      }
      rings.add(ring);
    }

    for (int si = 0; si < rings.length - 1; si++) {
      final r0 = rings[si];
      final r1 = rings[si + 1];
      final midAxis = (centers[si] + centers[si + 1]) * 0.5;
      for (int pi = 0; pi < ringLen; pi++) {
        final next = (pi + 1) % ringLen;
        final quadMid = (r0[pi] + r1[pi] + r1[next] + r0[next]) * 0.25;
        final col = quadMid.y >= midAxis.y ? wingColor : lowerWingColor;
        mesh.addQuad(r0[pi], r1[pi], r1[next], r0[next], col, hintOut: quadMid - midAxis, shininess: 0.24);
      }
    }

    // Cap the wingtip cleanly
    final tipRing = rings.last;
    final tipCenter = centers.last;
    final outDir = V3(side.toDouble(), 0, 0);
    for (int pi = 0; pi < ringLen; pi++) {
      final next = (pi + 1) % ringLen;
      mesh.addTri(tipCenter, tipRing[pi], tipRing[next], wingColor, hintOut: outDir, shininess: 0.22);
    }
  }

  static void _addSculptedFuselage(
    Mesh3D mesh, {
    required AircraftSpec3D spec,
    required double length,
    required double rad,
    required double vScale,
    required double bodyY,
    required Color bodyColor,
    Color? upperFuselage,
    required int radialSegs,
  }) {
    final isB747 = spec.upperDeck == 'b747-hump';
    final isA380 = spec.upperDeck == 'a380-full';
    final isB777 = spec.typeCode.startsWith('B77');
    final isA350 = spec.typeCode.startsWith('A35');
    final isFighter = spec.engineType == 'fighter';
    final isPointed = spec.noseShape == 'pointed';

    // Station table matching aircraftBuilder.ts: [zFrac (-0.5 nose..+0.5 tail), wS, hS, yOff, pinchX]
    final List<List<double>> stations = isB747
        ? const [
            [-0.505, 0.02, 0.02, -0.22, 1.0],
            [-0.482, 0.42, 0.36, -0.20, 1.0],
            [-0.445, 0.72, 0.64, -0.14, 1.0],
            [-0.405, 0.90, 0.92, -0.02, 1.0],
            [-0.355, 0.98, 1.18, 0.14, 1.0],
            [-0.29, 1.0, 1.24, 0.16, 1.0],
            [-0.18, 1.0, 1.23, 0.15, 1.0],
            [-0.02, 1.0, 1.06, 0.04, 1.0],
            [0.14, 1.0, 1.0, 0.0, 1.0],
            [0.28, 0.96, 0.96, 0.03, 1.0],
            [0.39, 0.72, 0.76, 0.14, 0.98],
            [0.47, 0.34, 0.40, 0.28, 0.90],
            [0.515, 0.02, 0.02, 0.36, 1.0],
          ]
        : isA380
            ? const [
                [-0.505, 0.02, 0.02, -0.16, 1.0],
                [-0.475, 0.50, 0.48, -0.14, 1.0],
                [-0.43, 0.80, 0.80, -0.07, 1.0],
                [-0.37, 0.96, 1.05, 0.01, 1.0],
                [-0.26, 1.0, 1.17, 0.04, 1.0],
                [0.18, 1.0, 1.17, 0.04, 1.0],
                [0.32, 0.90, 1.04, 0.09, 1.0],
                [0.42, 0.60, 0.70, 0.20, 0.95],
                [0.485, 0.26, 0.30, 0.30, 0.88],
                [0.516, 0.02, 0.02, 0.35, 1.0],
              ]
            : isB777
                ? const [
                    [-0.505, 0.02, 0.02, -0.16, 1.0],
                    [-0.480, 0.42, 0.40, -0.14, 1.0],
                    [-0.440, 0.74, 0.70, -0.08, 1.0],
                    [-0.380, 0.95, 0.94, -0.02, 1.0],
                    [-0.28, 1.0, 1.0, 0.0, 1.0],
                    [0.24, 1.0, 1.0, 0.0, 1.0],
                    [0.35, 0.86, 0.88, 0.08, 1.0],
                    [0.44, 0.48, 0.58, 0.19, 0.68],
                    [0.488, 0.20, 0.38, 0.25, 0.42], // Chisel tailcone
                    [0.520, 0.03, 0.10, 0.28, 0.35],
                  ]
                : isA350
                    ? const [
                        [-0.518, 0.02, 0.02, -0.22, 1.0],
                        [-0.490, 0.34, 0.32, -0.18, 1.0],
                        [-0.450, 0.64, 0.60, -0.11, 1.0],
                        [-0.390, 0.90, 0.88, -0.04, 1.0],
                        [-0.29, 1.0, 1.0, 0.0, 1.0],
                        [0.24, 1.0, 1.0, 0.0, 1.0],
                        [0.36, 0.83, 0.85, 0.09, 1.0],
                        [0.45, 0.44, 0.48, 0.24, 0.94],
                        [0.514, 0.02, 0.02, 0.33, 1.0],
                      ]
                    : (isPointed || isFighter)
                        ? const [
                            [-0.52, 0.02, 0.02, -0.04, 1.0],
                            [-0.43, 0.38, 0.34, -0.03, 1.0],
                            [-0.30, 0.74, 0.62, 0.0, 1.15],
                            [-0.12, 0.98, 0.78, 0.02, 1.25],
                            [0.16, 1.0, 0.78, 0.02, 1.25],
                            [0.35, 0.82, 0.66, 0.0, 1.1],
                            [0.49, 0.50, 0.46, 0.0, 1.0],
                            [0.515, 0.02, 0.02, 0.0, 1.0],
                          ]
                        : const [
                            [-0.505, 0.02, 0.02, -0.15, 1.0],
                            [-0.478, 0.44, 0.42, -0.12, 1.0],
                            [-0.438, 0.76, 0.72, -0.07, 1.0],
                            [-0.375, 0.95, 0.94, -0.01, 1.0],
                            [-0.29, 1.0, 1.0, 0.0, 1.0],
                            [0.24, 1.0, 1.0, 0.0, 1.0],
                            [0.36, 0.82, 0.84, 0.09, 1.0],
                            [0.455, 0.44, 0.48, 0.24, 0.94],
                            [0.512, 0.02, 0.02, 0.32, 1.0],
                          ];

    final rings = <List<V3>>[];
    final centers = <V3>[];
    for (final st in stations) {
      final z = st[0] * length;
      final yC = bodyY + st[3] * rad * vScale;
      final rx = rad * st[1] * st[4];
      final ry = rad * vScale * st[2];
      centers.add(V3(0, yC, z));

      final ring = <V3>[];
      for (int ri = 0; ri < radialSegs; ri++) {
        final a = (ri / radialSegs) * math.pi * 2;
        final ca = math.cos(a);
        final sa = math.sin(a);
        final bellyFlatten = sa < 0 ? 0.94 : 1.0;
        ring.add(V3(ca * rx, yC + sa * ry * bellyFlatten, z));
      }
      rings.add(ring);
    }

    final cutY = bodyY + (isB747 ? rad * vScale * 0.08 : -rad * vScale * 0.02);
    for (int si = 0; si < stations.length - 1; si++) {
      final r0 = rings[si];
      final r1 = rings[si + 1];
      final cMid = (centers[si] + centers[si + 1]) * 0.5;
      for (int ri = 0; ri < radialSegs; ri++) {
        final next = (ri + 1) % radialSegs;
        final quadMid = (r0[ri] + r0[next] + r1[next] + r1[ri]) * 0.25;
        final col = (upperFuselage != null && quadMid.y > cutY) ? upperFuselage : bodyColor;
        mesh.addQuad(r0[ri], r0[next], r1[next], r1[ri], col, hintOut: quadMid - cMid, shininess: 0.32);
      }
    }
  }

  static void _addTurbofan(
    Mesh3D mesh, {
    required double x,
    required double y,
    required double z,
    required double radius,
    required double length,
    required Color nacelleColor,
    required Color lipColor,
    required Color bodyColor,
    required bool chevrons,
    required bool includePylon,
    bool rearMount = false,
    Color? collarColor,
    MeshDetail detail = MeshDetail.high,
  }) {
    final segs = detail == MeshDetail.high ? 14 : (detail == MeshDetail.medium ? 10 : 8);
    final profile = <(double, double)>[
      (radius * 0.86, -length * 0.36),
      (radius * 0.94, -length * 0.51),
      (radius * 1.02, -length * 0.18),
      (radius * 1.00, length * 0.14),
      (radius * 0.84, length * 0.52),
    ];
    // Cowling
    mesh.addLatheY(x, y, z, profile, nacelleColor, segs: segs, rotX: math.pi / 2, shininess: 0.30);

    // Metallic intake lip ring
    final lipProfile = <(double, double)>[
      (radius * 0.84, -length * 0.44),
      (radius * 0.96, -length * 0.52),
      (radius * 0.99, -length * 0.44),
    ];
    mesh.addLatheY(x, y, z, lipProfile, lipColor, segs: segs, rotX: math.pi / 2, shininess: 0.55);

    // Accent engine collar band if specified (e.g., SAS blue / KLM sky blue)
    if (collarColor != null) {
      mesh.addCylinderZ(x, y, z - length * 0.33, radius * 0.995, radius * 1.025, length * 0.16, collarColor,
          segs: segs, openEnded: true, shininess: 0.32);
    }

    // Dark recessed fan disc + center cone spinner
    mesh.addCylinderZ(x, y, z - length * 0.36, radius * 0.84, radius * 0.84, length * 0.04, const Color(0xFF0F172A),
        segs: segs, shininess: 0.10);
    mesh.addCylinderZ(x, y, z - length * 0.42, radius * 0.04, radius * 0.24, length * 0.16, lipColor,
        segs: 8, shininess: 0.48);

    // Titanium core nozzle + exhaust cone plug
    mesh.addCylinderZ(x, y, z + length * 0.52, radius * 0.66, radius * 0.44, length * 0.44, const Color(0xFF334155),
        segs: math.max(8, segs - 2), shininess: 0.38);
    mesh.addCylinderZ(x, y, z + length * 0.82, radius * 0.42, radius * 0.03, length * 0.36, lipColor,
        segs: 8, shininess: 0.45);

    // Chevron teeth ring (787 / 747-8 / 777X / 737 MAX)
    if (chevrons && detail != MeshDetail.low) {
      const teeth = 8;
      for (int i = 0; i < teeth; i++) {
        final a = (i / teeth) * math.pi * 2;
        mesh.addBox(
          x + math.cos(a) * radius * 0.84,
          y + math.sin(a) * radius * 0.84,
          z + length * 0.52,
          radius * 0.22,
          radius * 0.22,
          length * 0.18,
          nacelleColor,
          rotZ: a,
        );
      }
    }

    // Aerodynamic wing/fuselage pylon
    if (includePylon) {
      if (rearMount) {
        mesh.addBox(x * 0.55, y, z + length * 0.05, (x.abs()) * 0.9, radius * 0.28, length * 0.60, bodyColor);
      } else {
        mesh.addBox(x, y + radius * 0.96, z + length * 0.18, radius * 0.30, radius * 1.10, length * 0.85, bodyColor);
      }
    }
  }

  static void _addTurboprop(
    Mesh3D mesh, {
    required double x,
    required double y,
    required double z,
    required double radius,
    required double length,
    required Color nacelleColor,
    required MeshDetail detail,
  }) {
    mesh.addCylinderZ(x, y, z, radius * 0.60, radius * 0.78, length, nacelleColor, segs: 10);
    mesh.addCylinderZ(x, y, z - length * 0.5 - radius * 0.38, radius * 0.04, radius * 0.50, radius * 0.95,
        const Color(0xFF1E293B),
        segs: 10);
    final bladeLen = radius * 2.1;
    final bladeCount = detail == MeshDetail.low ? 2 : 3;
    for (int i = 0; i < bladeCount; i++) {
      final a = (i * math.pi) / bladeCount;
      mesh.addBox(
        x,
        y,
        z - length * 0.5 - radius * 0.12,
        bladeLen * 2,
        radius * 0.18,
        radius * 0.06,
        const Color(0xFF1E293B),
        rotZ: a,
      );
    }
  }

  static void _addLandingGearBogie(
    Mesh3D mesh, {
    required double x,
    required double z,
    required double gearH,
    required double wheelR,
    required int wheelsPerSide,
    required Color doorColor,
    required int sideDir, // -1 left, 0 nose, +1 right
  }) {
    const strutCol = Color(0xFFCBD5E1);
    const chromeCol = Color(0xFFE2E8F0);
    const tireCol = Color(0xFF111827);

    // Upper shock strut & lower chrome oleo piston
    final upperH = gearH * 0.62;
    mesh.addCylinderY(x, wheelR + gearH - upperH * 0.5, z, wheelR * 0.34, wheelR * 0.30, upperH, strutCol, segs: 8);
    final lowerH = gearH * 0.54;
    mesh.addCylinderY(x, wheelR + lowerH * 0.42, z, wheelR * 0.22, wheelR * 0.22, lowerH, chromeCol,
        segs: 8, shininess: 0.48);

    // Hinged gear bay door
    final doorSide = sideDir == 0 ? 1 : sideDir;
    mesh.addBox(
      x + doorSide * wheelR * 1.35,
      wheelR + gearH * 0.72,
      z,
      wheelR * 0.16,
      gearH * 0.62,
      wheelR * (wheelsPerSide >= 4 ? 4.2 : 2.3),
      doorColor,
      rotZ: doorSide * 0.14,
    );

    final pairs = (wheelsPerSide ~/ 2).clamp(1, 3);
    final spacingZ = wheelR * 2.15;
    if (pairs > 1) {
      mesh.addBox(x, wheelR, z, wheelR * 0.46, wheelR * 0.32, (pairs - 1) * spacingZ + wheelR * 0.85, strutCol);
    }
    for (int r = 0; r < pairs; r++) {
      final rz = z + (r - (pairs - 1) / 2.0) * spacingZ;
      for (final s in const [-1.0, 1.0]) {
        final wx = x + s * wheelR * 0.88;
        mesh.addCylinderY(wx, wheelR, rz, wheelR, wheelR, wheelR * 0.64, tireCol,
            segs: 10, rotZ: math.pi / 2, shininess: 0.08);
        mesh.addCylinderY(wx, wheelR, rz, wheelR * 0.50, wheelR * 0.50, wheelR * 0.70, chromeCol,
            segs: 8, rotZ: math.pi / 2, shininess: 0.50);
      }
    }
  }

  /// Builds a complete 3D aircraft mesh centered near origin with nose at `-Z`, tail at `+Z`.
  static Mesh3D build({
    required AircraftSpec3D spec,
    required Color fuselageColor,
    required Color tailColor,
    required Color stripeColor,
    Color bellyColor = const Color(0xFFCBD5E1),
    Color? engineColor,
    Color? engineCollar,
    Color? upperFuselage,
    double unitScale = 1.0,
    bool showGear = false,
    bool selected = false,
    MeshDetail detail = MeshDetail.high,
  }) {
    final mesh = Mesh3D();
    final s = unitScale;
    final engCol = engineColor ?? fuselageColor;
    final lowerWingCol = Color.lerp(fuselageColor, const Color(0xFF94A3B8), 0.25)!;
    const darkMetal = Color(0xFF1E293B);
    const chrome = Color(0xFFE2E8F0);
    final glassCol = spec.cockpitMask ? const Color(0xFF0A1120) : const Color(0xFF172554);

    // === HELICOPTER ===
    if (spec.engineType == 'rotor') {
      final len = spec.lengthM * s * 1.15;
      final rad = spec.fuselageWidthM * 0.5 * s * 1.45;
      // Main rounded cabin pod
      mesh.addEllipsoid(0, rad * 1.42, -len * 0.08, rad * 0.96, rad * 0.88, rad * 1.62, fuselageColor,
          latSegs: 8, lonSegs: 12);
      // Wrap-around dark windshield bubble
      mesh.addEllipsoid(0, rad * 1.54, -len * 0.20, rad * 0.86, rad * 0.64, rad * 0.92, glassCol,
          latSegs: 6, lonSegs: 10, shininess: 0.60);
      // Tapered tail boom
      mesh.addCylinderZ(0, rad * 1.48, len * 0.30, rad * 0.36, rad * 0.18, len * 0.64, fuselageColor, segs: 10);
      // Tail fin + fenestron/tail rotor
      mesh.addBox(0, rad * 1.98, len * 0.58, rad * 0.16, rad * 1.25, rad * 0.72, tailColor);
      mesh.addBox(rad * 0.22, rad * 2.1, len * 0.58, rad * 0.08, rad * 0.95, rad * 0.16, darkMetal);
      // Rotor mast & 4-blade cross (2 orthogonal spars)
      mesh.addCylinderY(0, rad * 2.38, -len * 0.05, rad * 0.18, rad * 0.22, rad * 0.44, darkMetal, segs: 8);
      final bladeLen = spec.engineDiameterM * s * 1.15;
      for (int b = 0; b < 2; b++) {
        mesh.addBox(0, rad * 2.55, -len * 0.05, bladeLen, rad * 0.05, rad * 0.20, const Color(0xFF475569),
            rotY: (b * math.pi) / 2);
      }
      // Landing skids + crossbars
      for (final side in const [-1.0, 1.0]) {
        mesh.addCylinderZ(side * rad * 0.84, rad * 0.12, -len * 0.06, rad * 0.09, rad * 0.09, len * 0.56, darkMetal,
            segs: 6);
        for (final bz in [-len * 0.18, len * 0.08]) {
          mesh.addBox(side * rad * 0.68, rad * 0.52, bz, rad * 0.10, rad * 0.92, rad * 0.10, darkMetal,
              rotZ: side * 0.20);
        }
      }
      if (selected) {
        _addSelectionRing(mesh, math.max(spec.wingspanM * 0.5, spec.lengthM * 0.55) * s * 1.15);
      }
      return mesh;
    }

    final length = spec.lengthM * s;
    final spanHalf = spec.wingspanM * 0.5 * s;
    final fuseW = spec.fuselageWidthM * s;
    final fuseH = spec.fuselageHeightM * s;
    final rad = math.max(0.035, fuseW * 0.5);
    final vScale = math.max(0.75, fuseH / math.max(0.01, fuseW));
    final tailHeight = spec.tailHeightM * s;

    final isFighter = spec.engineType == 'fighter';
    final isPiston = spec.engineType == 'piston';
    final isTurboprop = spec.engineType == 'turboprop';
    final isHeavy = spec.lengthM >= 55;
    final isA380 = spec.upperDeck == 'a380-full';
    final isB747 = spec.upperDeck == 'b747-hump';

    final gearH = showGear ? math.max(0.09, fuseH * (isHeavy ? 0.56 : 0.50)) : 0.04;
    final bodyY = rad * vScale + gearH;

    // 1. SCULPTED MULTI-STATION FUSELAGE
    final radialSegs = detail == MeshDetail.high ? 18 : (detail == MeshDetail.medium ? 12 : 8);
    _addSculptedFuselage(
      mesh,
      spec: spec,
      length: length,
      rad: rad,
      vScale: vScale,
      bodyY: bodyY,
      bodyColor: fuselageColor,
      upperFuselage: (!isFighter && !isPiston) ? upperFuselage : null,
      radialSegs: radialSegs,
    );

    // 2. CHEATLINE STRIPE & CABIN WINDOW BAND
    if (!isFighter && !isPiston) {
      final stripeY = bodyY + (isB747 ? rad * vScale * 0.04 : -rad * vScale * 0.08);
      final stripeH = rad * vScale * (isB747 ? 0.14 : 0.20);
      mesh.addBox(0, stripeY, -length * 0.02, rad * 2.025, stripeH, length * 0.54, stripeColor);

      if (detail != MeshDetail.low) {
        final winY = bodyY + fuseH * (isA380 ? 0.02 : 0.14);
        final winH = fuseH * 0.14;
        mesh.addBox(0, winY, -length * 0.02, rad * 2.035, winH, length * 0.54, const Color(0xFF0F172A),
            shininess: 0.45);
        if (isA380) {
          mesh.addBox(0, bodyY + fuseH * 0.36, -length * 0.02, rad * 1.82, fuseH * 0.13, length * 0.50,
              const Color(0xFF0F172A),
              shininess: 0.45);
        } else if (isB747) {
          mesh.addBox(0, bodyY + fuseH * 0.44, -length * 0.21, rad * 1.84, fuseH * 0.13, length * 0.22,
              const Color(0xFF0F172A),
              shininess: 0.45);
        }
      }
    }

    // 3. COCKPIT WINDSHIELD & AIRBUS BANDIT MASK / FIGHTER CANOPY
    if (isFighter) {
      mesh.addEllipsoid(0, bodyY + rad * 0.72, -length * 0.17, rad * 0.54, rad * 0.48, rad * 1.65,
          const Color(0xFF0C4A6E),
          latSegs: 6, lonSegs: 10, shininess: 0.75);
    } else {
      final baseZ = isB747 ? -length * 0.365 : isA380 ? -length * 0.405 : -length * 0.415;
      final baseY = isB747
          ? bodyY + rad * vScale * 0.92
          : (isA380 ? bodyY + rad * vScale * 0.50 : bodyY + rad * vScale * 0.38);
      final wrapR = rad * (isB747 ? 0.78 : (isA380 ? 0.86 : 0.80));
      final paneAngles = const [-0.52, -0.26, 0.0, 0.26, 0.52];
      for (final ang in paneAngles) {
        final px = math.sin(ang) * wrapR * 0.94;
        final pz = baseZ + (1.0 - math.cos(ang)) * rad * 0.72;
        mesh.addBox(px, baseY, pz, rad * 0.28, rad * 0.19, rad * 0.09, glassCol,
            rotY: -ang, rotX: -0.32, shininess: 0.65);
      }
    }

    // Dorsal SATCOM hump
    if (!isFighter && !isPiston && !isTurboprop && detail == MeshDetail.high) {
      final dorsalY = bodyY + rad * vScale * (isB747 ? 1.15 : isA380 ? 1.18 : 1.01);
      mesh.addEllipsoid(0, dorsalY, length * 0.12, fuseW * 0.11, fuseH * 0.07, fuseW * 0.26, fuselageColor);
    }

    // 4. AIRFOIL-LOFTED SWEPT WINGS + BELLY FAIRING + FLAP-TRACK CANOES + WINGLETS
    final wingYOffset = spec.wingMount == 'high'
        ? bodyY + rad * vScale * 0.62
        : (spec.wingMount == 'mid' ? bodyY : bodyY - rad * vScale * 0.34);
    final rootChord = length * (isFighter ? 0.42 : (isPiston ? 0.17 : (isA380 ? 0.24 : (isHeavy ? 0.22 : 0.21))));
    final tipChord =
        rootChord * (isFighter ? 0.22 : ((isPiston || isTurboprop) ? 0.56 : (spec.wingletStyle == 'raked' ? 0.14 : 0.22)));
    final sweepZ = math.tan(spec.wingSweepDeg * math.pi / 180.0) * spanHalf;
    final rootThick = math.max(0.025 * s, rootChord * (isFighter ? 0.045 : 0.115));
    final tipThick = math.max(0.012 * s, tipChord * (isFighter ? 0.04 : 0.095));
    final isCompositeFlex = const {'A359', 'A35K', 'B788', 'B789', 'B78X', 'B779'}.contains(spec.typeCode);
    final dihedral = spec.wingMount == 'high'
        ? (isTurboprop ? -0.02 : -0.045)
        : (isCompositeFlex ? 0.09 : 0.068);
    final flexAmount = isCompositeFlex ? 0.045 : 0.012;
    final wingRootZ = isFighter ? -length * 0.05 : (isA380 ? -length * 0.12 : -length * 0.11);
    final yehudi = (isFighter || isPiston) ? 0.0 : (isA380 ? 0.34 : (isHeavy ? 0.24 : 0.16));

    // Sculpted belly wing-box fairing
    if (spec.wingMount == 'low' && !isPiston) {
      mesh.addEllipsoid(
        0,
        wingYOffset - rootThick * 0.12,
        wingRootZ + rootChord * 0.54,
        fuseW * 0.58,
        fuseH * 0.26,
        rootChord * 0.72,
        bellyColor,
      );
    }

    for (final side in const [-1, 1]) {
      _addAirfoilWing(
        mesh,
        offsetY: wingYOffset,
        offsetZ: wingRootZ,
        spanHalf: spanHalf,
        rootChord: rootChord,
        tipChord: tipChord,
        sweepZ: sweepZ,
        rootThick: rootThick,
        tipThick: tipThick,
        side: side,
        dihedralRad: dihedral,
        flexAmount: flexAmount,
        yehudiKink: yehudi,
        wingColor: fuselageColor,
        lowerWingColor: lowerWingCol,
        detail: detail,
      );

      // Tapered flap-track canoe fairings below wing trailing edge
      if (spec.flapTrackFairings > 0 && detail != MeshDetail.low) {
        final count = detail == MeshDetail.high ? spec.flapTrackFairings : math.min(2, spec.flapTrackFairings);
        for (int f = 1; f <= count; f++) {
          final t = 0.16 + (f - 0.65) * (0.64 / math.max(1, spec.flapTrackFairings));
          final fx = side * spanHalf * t;
          final fy =
              wingYOffset + math.sin(dihedral) * t * spanHalf + flexAmount * spanHalf * math.pow(t, 2.3) - rootThick * 0.42;
          final kinkBoost = t < 0.34 ? 1.0 - t / 0.34 : 0.0;
          final localChord =
              rootChord + (tipChord - rootChord) * math.pow(t, 0.92) + rootChord * yehudi * kinkBoost * 0.45;
          final fz = wingRootZ + sweepZ * t + localChord * 0.94;
          final canoeLen = localChord * (0.46 - t * 0.14);
          final canoeR = math.max(0.02 * s, rootThick * (0.28 - t * 0.08));
          mesh.addCylinderZ(fx, fy, fz, canoeR, canoeR * 0.25, canoeLen, bellyColor, segs: 6);
        }
      }

      // Authentic Wingtips (A380 double fence / Sharklet / Cant / Boeing raked / MAX split)
      final tipX = side * spanHalf;
      final tipY = wingYOffset + math.sin(dihedral) * spanHalf + flexAmount * spanHalf;
      final tipZ = wingRootZ + sweepZ;

      if (isA380) {
        final fenceH = spanHalf * 0.11;
        mesh.addBox(tipX, tipY + fenceH * 0.16, tipZ + tipChord * 0.54, math.max(0.02 * s, tipThick * 0.7), fenceH,
            tipChord * 1.1, tailColor);
        mesh.addBox(tipX, tipY - fenceH * 0.22, tipZ + tipChord * 0.60, math.max(0.02 * s, tipThick * 0.7),
            fenceH * 0.45, tipChord * 0.85, tailColor);
      } else if (spec.wingletStyle == 'sharklet' || spec.wingletStyle == 'cant') {
        final wH = spanHalf * (spec.wingletStyle == 'cant' ? 0.18 : 0.14);
        final cant = spec.wingletStyle == 'cant' ? 0.34 : 0.22;
        mesh.addBox(
          tipX + side * wH * math.sin(cant) * 0.48,
          tipY + wH * 0.48,
          tipZ + tipChord * 0.65,
          math.max(0.02 * s, tipThick * 0.7),
          wH,
          tipChord * 0.88,
          tailColor,
          rotZ: -side * cant,
          rotX: 0.38,
        );
      } else if (spec.wingletStyle == 'raked') {
        final extSpan = spanHalf * 0.15;
        mesh.addBox(
          tipX + side * extSpan * 0.48,
          tipY + math.sin(dihedral + 0.08) * extSpan * 0.48,
          tipZ + tipChord * 0.65 + sweepZ * 0.12,
          extSpan,
          tipThick * 0.75,
          tipChord * 0.78,
          fuselageColor,
          rotY: -side * 0.55,
          rotZ: side * (dihedral + 0.08),
        );
      } else if (spec.wingletStyle == 'split') {
        final wH = spanHalf * 0.135;
        mesh.addBox(
          tipX + side * wH * 0.12,
          tipY + wH * 0.46,
          tipZ + tipChord * 0.62,
          math.max(0.02 * s, tipThick * 0.7),
          wH,
          tipChord * 0.82,
          tailColor,
          rotZ: -side * 0.26,
          rotX: 0.34,
        );
        mesh.addBox(
          tipX + side * wH * 0.14,
          tipY - wH * 0.22,
          tipZ + tipChord * 0.64,
          math.max(0.018 * s, tipThick * 0.65),
          wH * 0.56,
          tipChord * 0.72,
          tailColor,
          rotZ: side * 0.36,
        );
      }

      // Red port / Green starboard navigation lights
      if (detail != MeshDetail.low) {
        mesh.addBox(tipX, tipY, tipZ + tipChord * 0.15, 0.08 * s * length / 30, 0.08 * s * length / 30,
            0.08 * s * length / 30, side == -1 ? const Color(0xFFEF4444) : const Color(0xFF22C55E),
            unlit: true);
      }
    }

    // 5. ENGINES (UNDERWING / TRIJET / REAR / FIGHTER / PROP)
    final engR = math.max(0.032 * s, spec.engineDiameterM * 0.5 * s);
    final engLen = math.max(0.14 * s, engR * (isTurboprop ? 3.2 : (spec.typeCode.startsWith('B77') ? 3.2 : 2.95)));

    if (spec.engineMount == 'underwing') {
      final stations = spec.engineCount == 4 ? const [-0.62, -0.32, 0.32, 0.62] : const [-0.33, 0.33];
      for (final rel in stations) {
        final absRel = rel.abs();
        final ex = rel * spanHalf;
        final wingHAtX =
            wingYOffset + math.sin(dihedral) * (absRel * spanHalf) + flexAmount * spanHalf * math.pow(absRel, 2.3);
        final leadingZ = wingRootZ + sweepZ * absRel;
        if (isTurboprop) {
          _addTurboprop(mesh,
              x: ex, y: wingHAtX - engR * 0.35, z: leadingZ + engLen * 0.14, radius: engR, length: engLen, nacelleColor: engCol, detail: detail);
        } else {
          final forwardPush =
              spec.engineCount == 4 ? (absRel < 0.4 ? -engLen * 0.24 : -engLen * 0.12) : -engLen * 0.20;
          _addTurbofan(mesh,
              x: ex,
              y: wingHAtX - engR * 1.24,
              z: leadingZ + forwardPush,
              radius: engR,
              length: engLen,
              nacelleColor: engCol,
              lipColor: chrome,
              bodyColor: fuselageColor,
              chevrons: spec.chevrons,
              includePylon: true,
              collarColor: engineCollar,
              detail: detail);
        }
      }
    } else if (spec.engineMount == 'trijet') {
      for (final rel in const [-0.35, 0.35]) {
        final ex = rel * spanHalf;
        final leadingZ = wingRootZ + sweepZ * rel.abs();
        final wingHAtX = wingYOffset + math.sin(dihedral) * ex.abs();
        _addTurbofan(mesh,
            x: ex,
            y: wingHAtX - engR * 1.24,
            z: leadingZ - engLen * 0.15,
            radius: engR,
            length: engLen,
            nacelleColor: engCol,
            lipColor: chrome,
            bodyColor: fuselageColor,
            chevrons: false,
            includePylon: true,
            detail: detail);
      }
      _addTurbofan(mesh,
          x: 0,
          y: bodyY + rad * vScale * 1.12,
          z: length * 0.34,
          radius: engR * 0.94,
          length: engLen * 1.12,
          nacelleColor: tailColor,
          lipColor: chrome,
          bodyColor: fuselageColor,
          chevrons: false,
          includePylon: false,
          detail: detail);
    } else if (spec.engineMount == 'rear') {
      if (isFighter) {
        final offsets = spec.engineCount == 2 ? [-rad * 0.42, rad * 0.42] : [0.0];
        for (final ox in offsets) {
          mesh.addCylinderZ(ox, bodyY, length * 0.47, engR * 0.85, engR * 0.72, engLen * 0.58, darkMetal, segs: 10);
          mesh.addCylinderZ(
              ox, bodyY, length * 0.47 + engLen * 0.30, engR * 0.56, engR * 0.50, 0.04 * s, const Color(0xFFF97316),
              segs: 10, unlit: true);
        }
      } else {
        for (final side in const [-1.0, 1.0]) {
          _addTurbofan(mesh,
              x: side * (rad + engR * 1.18),
              y: bodyY + rad * 0.25,
              z: length * 0.24,
              radius: engR,
              length: engLen,
              nacelleColor: engCol,
              lipColor: chrome,
              bodyColor: fuselageColor,
              chevrons: false,
              includePylon: true,
              rearMount: true,
              detail: detail);
        }
      }
    } else if (spec.engineMount == 'nose') {
      mesh.addCylinderZ(0, bodyY, -length * 0.53, rad * 0.03, rad * 0.30, rad * 0.65, darkMetal, segs: 8);
      mesh.addBox(0, bodyY, -length * 0.52, spanHalf * 0.48, rad * 0.14, rad * 0.08, darkMetal, rotZ: 0.4);
    }

    // 6. SWEPT VERTICAL TAIL FIN(S) & HORIZONTAL STABILIZERS
    final finRootY = bodyY + rad * vScale * (isA380 ? 0.54 : 0.44);
    final finH = math.max(0.18 * s, tailHeight - finRootY + gearH * 0.22);
    final finRootChord = length * (isA380 ? 0.22 : 0.17);
    final finThick = math.max(0.025 * s, fuseW * 0.10);

    if (spec.tailType == 'twin-fin') {
      for (final side in const [-1.0, 1.0]) {
        _addSweptFin(
          mesh,
          cx: side * rad * 0.72,
          baseY: bodyY + rad * 0.34,
          rootZ: length * 0.26,
          finH: finH,
          rootChord: finRootChord * 0.92,
          thick: finThick * 0.65,
          cantZ: side * -0.34,
          color: tailColor,
        );
      }
    } else {
      _addSweptFin(
        mesh,
        cx: 0,
        baseY: finRootY,
        rootZ: length * 0.29,
        finH: finH,
        rootChord: finRootChord,
        thick: finThick,
        cantZ: 0,
        color: tailColor,
      );
    }

    final hStabY = spec.tailType == 't-tail' ? finRootY + finH * 0.95 : bodyY + rad * vScale * 0.22;
    final hStabZ = spec.tailType == 't-tail' ? length * 0.41 : length * 0.37;
    final hSpan = spanHalf * (spec.tailType == 't-tail' ? 0.34 : 0.38);
    for (final side in const [-1, 1]) {
      _addAirfoilWing(
        mesh,
        offsetY: hStabY,
        offsetZ: hStabZ,
        spanHalf: hSpan,
        rootChord: finRootChord * 0.78,
        tipChord: finRootChord * 0.24,
        sweepZ: hSpan * 0.56,
        rootThick: math.max(0.018 * s, rootThick * 0.46),
        tipThick: math.max(0.008 * s, tipThick * 0.40),
        side: side,
        dihedralRad: spec.tailType == 't-tail' ? 0.0 : 0.10,
        yehudiKink: 0.0,
        camber: -0.01,
        wingColor: fuselageColor,
        lowerWingColor: lowerWingCol,
        detail: detail == MeshDetail.high ? MeshDetail.medium : MeshDetail.low,
      );
    }

    // 7. MULTI-WHEEL LANDING GEAR
    if (showGear) {
      final wheelR = math.max(0.025 * s, (isHeavy ? 0.62 : 0.44) * s);
      _addLandingGearBogie(mesh,
          x: 0, z: -length * 0.35, gearH: gearH, wheelR: wheelR * 0.78, wheelsPerSide: 2, doorColor: fuselageColor, sideDir: 0);
      final wingMainWheels = (spec.typeCode.startsWith('B77') || spec.typeCode == 'A35K') ? 6 : (isHeavy ? 4 : 2);
      final wingGearX = math.max(rad * 1.18, spanHalf * 0.165);
      for (final side in const [-1, 1]) {
        _addLandingGearBogie(mesh,
            x: side * wingGearX,
            z: length * 0.03,
            gearH: gearH,
            wheelR: wheelR,
            wheelsPerSide: wingMainWheels,
            doorColor: fuselageColor,
            sideDir: side);
      }
      if (isA380 || isB747) {
        final bodyTruckWheels = isA380 ? 6 : 4;
        for (final side in const [-1, 1]) {
          _addLandingGearBogie(mesh,
              x: side * rad * 0.56,
              z: length * 0.075,
              gearH: gearH,
              wheelR: wheelR,
              wheelsPerSide: bodyTruckWheels,
              doorColor: fuselageColor,
              sideDir: side);
        }
      }
    }

    // Anti-collision dorsal beacon
    if (detail != MeshDetail.low) {
      mesh.addBox(
        0,
        bodyY + rad * vScale * (isB747 ? 1.24 : (isA380 ? 1.20 : 1.04)),
        -length * 0.04,
        0.16 * s,
        0.14 * s,
        0.16 * s,
        const Color(0xFFEF4444),
        unlit: true,
      );
    }

    if (selected) {
      _addSelectionRing(mesh, math.max(spanHalf, length * 0.55) * 1.18);
    }
    return mesh;
  }

  static void _addSweptFin(
    Mesh3D mesh, {
    required double cx,
    required double baseY,
    required double rootZ,
    required double finH,
    required double rootChord,
    required double thick,
    required double cantZ,
    required Color color,
  }) {
    final ht = thick * 0.5;
    V3 pt(double lx, double ly, double lz) {
      var v = V3(lx, ly, lz);
      if (cantZ != 0) v = v.rotateZ(cantZ);
      return V3(cx + v.x, baseY + v.y, rootZ + v.z);
    }

    // Two-tier lofted swept vertical stabilizer + smooth dorsal fillet
    final zRLe = -rootChord * 0.12;
    final zRTe = rootChord * 1.0;
    final zMLe = rootChord * 0.34;
    final zMTe = rootChord * 1.08;
    final zTLe = rootChord * 0.72;
    final zTTe = rootChord * 1.18;

    final rL0 = pt(-ht, 0, zRLe), rL1 = pt(-ht, 0, zRTe);
    final rR0 = pt(ht, 0, zRLe), rR1 = pt(ht, 0, zRTe);
    final mL0 = pt(-ht * 0.8, finH * 0.38, zMLe), mL1 = pt(-ht * 0.8, finH * 0.38, zMTe);
    final mR0 = pt(ht * 0.8, finH * 0.38, zMLe), mR1 = pt(ht * 0.8, finH * 0.38, zMTe);
    final tL0 = pt(-ht * 0.45, finH, zTLe), tL1 = pt(-ht * 0.45, finH, zTTe);
    final tR0 = pt(ht * 0.45, finH, zTLe), tR1 = pt(ht * 0.45, finH, zTTe);

    final cMid = pt(0, finH * 0.5, rootChord * 0.65);
    // Left & right sides
    mesh.addQuad(rL0, rL1, mL1, mL0, color, hintOut: pt(-1, finH * 0.2, rootChord * 0.4) - cMid);
    mesh.addQuad(mL0, mL1, tL1, tL0, color, hintOut: pt(-1, finH * 0.7, rootChord * 0.7) - cMid);
    mesh.addQuad(rR0, mR0, mR1, rR1, color, hintOut: pt(1, finH * 0.2, rootChord * 0.4) - cMid);
    mesh.addQuad(mR0, tR0, tR1, mR1, color, hintOut: pt(1, finH * 0.7, rootChord * 0.7) - cMid);
    // Leading edge, trailing edge & top cap
    mesh.addQuad(rL0, mL0, mR0, rR0, color, hintOut: pt(0, finH * 0.2, -1));
    mesh.addQuad(mL0, tL0, tR0, mR0, color, hintOut: pt(0, finH * 0.7, -1));
    mesh.addQuad(rL1, rR1, mR1, mL1, color, hintOut: pt(0, finH * 0.2, 2));
    mesh.addQuad(mL1, mR1, tR1, tL1, color, hintOut: pt(0, finH * 0.7, 2));
    mesh.addQuad(tL0, tL1, tR1, tR0, color, hintOut: pt(0, finH + 1, rootChord));
  }

  static void _addSelectionRing(Mesh3D mesh, double radius) {
    const segs = 24;
    const thick = 0.08;
    for (int i = 0; i < segs; i++) {
      final a0 = (i / segs) * math.pi * 2;
      final a1 = ((i + 1) / segs) * math.pi * 2;
      final x0 = math.cos(a0) * radius;
      final z0 = math.sin(a0) * radius;
      final x1 = math.cos(a1) * radius;
      final z1 = math.sin(a1) * radius;
      final x0o = math.cos(a0) * (radius + thick);
      final z0o = math.sin(a0) * (radius + thick);
      final x1o = math.cos(a1) * (radius + thick);
      final z1o = math.sin(a1) * (radius + thick);
      mesh.addQuad(
        V3(x0, 0.08, z0),
        V3(x0o, 0.08, z0o),
        V3(x1o, 0.08, z1o),
        V3(x1, 0.08, z1),
        const Color(0xFFF59E0B),
        unlit: true,
        doubleSided: true,
      );
    }
  }
}
