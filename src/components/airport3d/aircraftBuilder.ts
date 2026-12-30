import * as THREE from 'three';
import type { AircraftSpec } from '../../lib/aircraftSpecs';

export interface LiverySpec {
  name: string;
  typeCode: string;
  fuselage: string;
  stripe: string;
  tail: string;
  belly: string;
  engine: string;
  engineCollar?: string;
  upperFuselage?: string;
  showTailLogoText?: string;
}

/**
 * Metric scale for 3D aircraft models inside the airport diorama.
 * True relative dimensions (length, wingspan, width, engine diameter, tail height).
 */
export const AIRCRAFT_UNITS_PER_M = 0.048;

let _sharedWindowTex: THREE.CanvasTexture | null = null;
let _sharedUpperWindowTex: THREE.CanvasTexture | null = null;
let _sharedFanTex: THREE.CanvasTexture | null = null;
let _sharedWingPanelTex: THREE.CanvasTexture | null = null;

function getWindowStripTexture(dense = false): THREE.CanvasTexture {
  if (!dense && _sharedWindowTex) return _sharedWindowTex;
  if (dense && _sharedUpperWindowTex) return _sharedUpperWindowTex;
  const c = document.createElement('canvas');
  c.width = 1024;
  c.height = 128;
  const ctx = c.getContext('2d')!;
  ctx.clearRect(0, 0, 1024, 128);

  const doorXs = dense ? [130, 380, 650, 880] : [100, 330, 640, 895];
  const step = dense ? 18 : 16;

  // Fine cabin window row
  for (let x = 36; x < 990; x += step) {
    if (doorXs.some((d) => Math.abs(x - d) < 20)) continue;
    ctx.fillStyle = '#0B1220';
    ctx.beginPath();
    ctx.roundRect(x, 42, 8.5, 19, 4);
    ctx.fill();
    ctx.strokeStyle = 'rgba(148, 163, 184, 0.55)';
    ctx.lineWidth = 1.2;
    ctx.stroke();
    // Subtle cabin interior glint
    ctx.fillStyle = 'rgba(226, 232, 240, 0.35)';
    ctx.beginPath();
    ctx.roundRect(x + 1.5, 44.5, 5.2, 6, 2);
    ctx.fill();
  }

  // Crisp passenger doors & outline latches
  for (const dx of doorXs) {
    ctx.strokeStyle = 'rgba(15, 23, 42, 0.72)';
    ctx.lineWidth = 2.6;
    ctx.beginPath();
    ctx.roundRect(dx - 11, 22, 22, 64, 5);
    ctx.stroke();
    ctx.fillStyle = 'rgba(15, 23, 42, 0.85)';
    ctx.beginPath();
    ctx.roundRect(dx - 3.5, 36, 7, 11, 2);
    ctx.fill();
    ctx.fillStyle = 'rgba(100, 116, 139, 0.7)';
    ctx.fillRect(dx + 4, 54, 4, 2.5);
  }

  // Subtle fuselage panel seam line & static dots
  ctx.strokeStyle = 'rgba(71, 85, 105, 0.22)';
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.moveTo(0, 92);
  ctx.lineTo(1024, 92);
  ctx.stroke();

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  if (dense) _sharedUpperWindowTex = tex;
  else _sharedWindowTex = tex;
  return tex;
}

function getFanFaceTexture(): THREE.CanvasTexture {
  if (_sharedFanTex) return _sharedFanTex;
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 256;
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = '#070B12';
  ctx.fillRect(0, 0, 256, 256);
  const cx = 128;
  const cy = 128;
  // Dense swept wide-chord fan blades (26 blades matching Trent XWB / GE90)
  for (let i = 0; i < 26; i++) {
    const a = (i / 26) * Math.PI * 2;
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(a);
    const grad = ctx.createLinearGradient(18, -8, 120, 10);
    grad.addColorStop(0, '#1E293B');
    grad.addColorStop(0.55, '#64748B');
    grad.addColorStop(0.85, '#94A3B8');
    grad.addColorStop(1, '#334155');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.moveTo(16, -4);
    ctx.quadraticCurveTo(68, -14, 120, -10);
    ctx.lineTo(120, 8);
    ctx.quadraticCurveTo(66, 2, 16, 4);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
  // Titanium leading-edge sheen ring
  ctx.strokeStyle = 'rgba(226, 232, 240, 0.35)';
  ctx.lineWidth = 4;
  ctx.beginPath();
  ctx.arc(cx, cy, 118, 0, Math.PI * 2);
  ctx.stroke();

  // Dark spinner cone + iconic white safety spiral
  ctx.fillStyle = '#0F172A';
  ctx.beginPath();
  ctx.arc(cx, cy, 26, 0, Math.PI * 2);
  ctx.fill();
  ctx.strokeStyle = '#F8FAFC';
  ctx.lineWidth = 5;
  ctx.lineCap = 'round';
  ctx.beginPath();
  for (let t = 0; t <= 1.0; t += 0.04) {
    const ang = t * Math.PI * 2.2;
    const rad = 2 + t * 19;
    const px = cx + Math.cos(ang) * rad;
    const py = cy + Math.sin(ang) * rad;
    if (t === 0) ctx.moveTo(px, py);
    else ctx.lineTo(px, py);
  }
  ctx.stroke();

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  _sharedFanTex = tex;
  return tex;
}

function getWingPanelTexture(): THREE.CanvasTexture {
  if (_sharedWingPanelTex) return _sharedWingPanelTex;
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 512;
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = '#E8ECF1';
  ctx.fillRect(0, 0, 512, 512);

  // Subtle wingbox grey center corogard strip
  ctx.fillStyle = '#CFD6DF';
  ctx.fillRect(0, 128, 512, 230);

  // Panel seam grid + slat & flap control surface lines
  ctx.strokeStyle = 'rgba(51, 65, 85, 0.25)';
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(0, 82);
  ctx.lineTo(512, 82);
  ctx.moveTo(0, 385);
  ctx.lineTo(512, 385);
  ctx.moveTo(0, 442);
  ctx.lineTo(512, 442);
  ctx.stroke();

  for (let x = 48; x < 512; x += 64) {
    ctx.strokeStyle = 'rgba(51, 65, 85, 0.14)';
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.moveTo(x, 0);
    ctx.lineTo(x, 512);
    ctx.stroke();
  }

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  _sharedWingPanelTex = tex;
  return tex;
}

/**
 * Generates a real cambered NACA-style airfoil cross-section loop (u in [0, 1], v thickness).
 * Ordered CCW when viewed from +X so lofted triangles wind cleanly outward.
 */
function sampleAirfoil(steps = 12, camber = 0.018): Array<[number, number]> {
  const upper: Array<[number, number]> = [];
  const lower: Array<[number, number]> = [];
  for (let i = 0; i <= steps; i++) {
    // Cosine spacing gives silky smooth rounded leading edge
    const beta = (i / steps) * Math.PI;
    const x = 0.5 * (1 - Math.cos(beta));
    // Standard NACA 4-digit thickness distribution (max ~1.0 at x=0.3)
    const yt =
      5 *
      (0.2969 * Math.sqrt(Math.max(0, x)) -
        0.126 * x -
        0.3516 * x * x +
        0.2843 * x * x * x -
        0.1015 * x * x * x * x);
    const yc = camber * Math.sin(x * Math.PI);
    upper.push([x, yc + yt]);
    if (i > 0 && i < steps) lower.push([x, yc - yt * 0.72]);
  }
  return [...upper, ...lower.reverse()];
}

/**
 * Builds a smooth lofted cambered airfoil wing with realistic Yehudi trailing-edge crank,
 * gradual dihedral curve (composite flex), taper, and clean UV mapping.
 * Built for the +X right wing; mirror X using buildAirfoilWing(..., side = -1).
 */
function buildAirfoilWing(params: {
  spanHalf: number;
  rootChord: number;
  tipChord: number;
  sweepZ: number;
  rootThick: number;
  tipThick: number;
  side: 1 | -1;
  dihedralRad: number;
  flexAmount?: number;
  yehudiKink?: number; // 0..0.45 trailing-edge root chord boost
  camber?: number;
}): THREE.BufferGeometry {
  const {
    spanHalf,
    rootChord,
    tipChord,
    sweepZ,
    rootThick,
    tipThick,
    side,
    dihedralRad,
    flexAmount = 0,
    yehudiKink = 0.2,
    camber = 0.02,
  } = params;

  const spanStations = [0, 0.14, 0.34, 0.58, 0.8, 1.0];
  const profile = sampleAirfoil(10, camber);
  const ringLen = profile.length;

  const positions: number[] = [];
  const uvs: number[] = [];
  const indices: number[] = [];

  for (let si = 0; si < spanStations.length; si++) {
    const t = spanStations[si];
    const x = side * t * spanHalf;
    const leadZ = sweepZ * t;
    // Yehudi trailing-edge crank keeps inboard chord deeper (matches A350/B777/B747/A380!)
    const kinkBoost = t < 0.34 ? 1 - t / 0.34 : 0;
    const chord =
      rootChord + (tipChord - rootChord) * Math.pow(t, 0.92) + rootChord * yehudiKink * kinkBoost * 0.45;
    const thick = rootThick + (tipThick - rootThick) * t;
    const yBase = Math.sin(dihedralRad) * t * spanHalf + flexAmount * spanHalf * Math.pow(t, 2.3);

    for (let pi = 0; pi < ringLen; pi++) {
      const [u, v] = profile[pi];
      positions.push(x, yBase + v * thick, leadZ + u * chord);
      uvs.push(t, u);
    }
  }

  for (let si = 0; si < spanStations.length - 1; si++) {
    const r0 = si * ringLen;
    const r1 = (si + 1) * ringLen;
    for (let pi = 0; pi < ringLen; pi++) {
      const next = (pi + 1) % ringLen;
      if (side === 1) {
        indices.push(r0 + pi, r1 + pi, r1 + next);
        indices.push(r0 + pi, r1 + next, r0 + next);
      } else {
        indices.push(r0 + pi, r1 + next, r1 + pi);
        indices.push(r0 + pi, r0 + next, r1 + next);
      }
    }
  }

  // Cap the wingtip cleanly
  const tipRing = (spanStations.length - 1) * ringLen;
  const tipCenterIdx = positions.length / 3;
  let cx = 0;
  let cy = 0;
  let cz = 0;
  for (let pi = 0; pi < ringLen; pi++) {
    cx += positions[(tipRing + pi) * 3];
    cy += positions[(tipRing + pi) * 3 + 1];
    cz += positions[(tipRing + pi) * 3 + 2];
  }
  positions.push(cx / ringLen, cy / ringLen, cz / ringLen);
  uvs.push(1, 0.5);
  for (let pi = 0; pi < ringLen; pi++) {
    const next = (pi + 1) % ringLen;
    if (side === 1) indices.push(tipRing + pi, tipCenterIdx, tipRing + next);
    else indices.push(tipRing + pi, tipRing + next, tipCenterIdx);
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

/**
 * Builds a custom multi-station sculpted fuselage with exact nose, hump, oval A380 deck,
 * or flattened vertical B777 chisel APU tailcone.
 * Oriented along Z axis: nose at -length/2, tail at +length/2.
 */
function buildSculptedFuselage(
  spec: AircraftSpec,
  length: number,
  rad: number,
  vScale: number,
  radialSegs = 28
): THREE.BufferGeometry {
  const isB747 = spec.upperDeck === 'b747-hump';
  const isA380 = spec.upperDeck === 'a380-full';
  const isB777 = spec.typeCode.startsWith('B77');
  const isA350 = spec.typeCode.startsWith('A35');
  const isFighter = spec.engineType === 'fighter';
  const isPointed = spec.noseShape === 'pointed';

  // Station table: [zFrac (-0.5 nose .. +0.5 tail), widthScale, heightScale, yCenterOffsetFrac, pinchX]
  const stations: Array<[number, number, number, number, number]> = isB747
    ? [
        [-0.505, 0.01, 0.01, -0.22, 1.0],
        [-0.482, 0.42, 0.36, -0.20, 1.0],
        [-0.445, 0.72, 0.64, -0.14, 1.0],
        [-0.405, 0.90, 0.92, -0.02, 1.0],
        [-0.355, 0.98, 1.18, 0.14, 1.0], // Iconic B747 forehead crown rises behind sloped cockpit
        [-0.29, 1.0, 1.24, 0.16, 1.0],
        [-0.20, 1.0, 1.24, 0.16, 1.0],
        [-0.10, 1.0, 1.20, 0.12, 1.0],
        [0.0, 1.0, 1.05, 0.03, 1.0], // Smooth aerodynamic hump blend into main spine!
        [0.10, 1.0, 1.0, 0.0, 1.0],
        [0.24, 0.99, 0.99, 0.01, 1.0],
        [0.34, 0.86, 0.88, 0.09, 1.0],
        [0.44, 0.50, 0.56, 0.24, 0.95],
        [0.495, 0.18, 0.24, 0.34, 0.85],
        [0.515, 0.01, 0.01, 0.36, 1.0],
      ]
    : isA380
      ? [
          [-0.505, 0.01, 0.01, -0.16, 1.0],
          [-0.48, 0.48, 0.46, -0.14, 1.0],
          [-0.44, 0.78, 0.78, -0.08, 1.0],
          [-0.38, 0.95, 1.02, 0.0, 1.0],
          [-0.30, 1.0, 1.15, 0.04, 1.0],
          [-0.15, 1.0, 1.18, 0.04, 1.0],
          [0.15, 1.0, 1.18, 0.04, 1.0],
          [0.28, 0.96, 1.12, 0.06, 1.0],
          [0.38, 0.74, 0.86, 0.15, 1.0],
          [0.46, 0.42, 0.50, 0.27, 0.92],
          [0.502, 0.16, 0.20, 0.33, 0.85],
          [0.516, 0.01, 0.01, 0.35, 1.0],
        ]
      : isB777
        ? [
            [-0.505, 0.01, 0.01, -0.16, 1.0],
            [-0.484, 0.38, 0.36, -0.14, 1.0],
            [-0.452, 0.68, 0.64, -0.09, 1.0],
            [-0.405, 0.90, 0.88, -0.03, 1.0],
            [-0.34, 0.99, 0.99, 0.0, 1.0],
            [-0.22, 1.0, 1.0, 0.0, 1.0],
            [0.24, 1.0, 1.0, 0.0, 1.0],
            [0.34, 0.88, 0.90, 0.07, 1.0],
            [0.42, 0.56, 0.66, 0.17, 0.78],
            [0.475, 0.24, 0.42, 0.24, 0.46], // Signature flattened B777 vertical chisel blade tailcone!
            [0.512, 0.08, 0.20, 0.27, 0.32],
            [0.52, 0.01, 0.01, 0.28, 1.0],
          ]
        : isA350
          ? [
              [-0.518, 0.01, 0.01, -0.22, 1.0], // Drooping sleek A350 nose tip
              [-0.495, 0.30, 0.28, -0.19, 1.0],
              [-0.462, 0.58, 0.54, -0.13, 1.0],
              [-0.415, 0.84, 0.80, -0.06, 1.0],
              [-0.35, 0.97, 0.96, -0.01, 1.0],
              [-0.26, 1.0, 1.0, 0.0, 1.0],
              [0.24, 1.0, 1.0, 0.0, 1.0],
              [0.35, 0.85, 0.87, 0.08, 1.0],
              [0.44, 0.48, 0.52, 0.22, 0.94],
              [0.495, 0.18, 0.22, 0.31, 0.86],
              [0.514, 0.01, 0.01, 0.33, 1.0],
            ]
          : isPointed || isFighter
            ? [
                [-0.52, 0.01, 0.01, -0.04, 1.0],
                [-0.44, 0.36, 0.32, -0.03, 1.0],
                [-0.32, 0.72, 0.62, 0.0, 1.15],
                [-0.14, 0.96, 0.78, 0.02, 1.25],
                [0.14, 1.0, 0.78, 0.02, 1.25],
                [0.34, 0.82, 0.66, 0.0, 1.1],
                [0.48, 0.52, 0.48, 0.0, 1.0],
                [0.51, 0.01, 0.01, 0.0, 1.0],
              ]
            : [
                [-0.505, 0.01, 0.01, -0.15, 1.0],
                [-0.482, 0.40, 0.38, -0.13, 1.0],
                [-0.448, 0.70, 0.66, -0.08, 1.0],
                [-0.398, 0.92, 0.90, -0.02, 1.0],
                [-0.33, 1.0, 1.0, 0.0, 1.0],
                [0.24, 1.0, 1.0, 0.0, 1.0],
                [0.35, 0.84, 0.86, 0.08, 1.0],
                [0.445, 0.48, 0.52, 0.22, 0.95],
                [0.495, 0.18, 0.22, 0.30, 0.88],
                [0.512, 0.01, 0.01, 0.32, 1.0],
              ];

  const positions: number[] = [];
  const uvs: number[] = [];
  const indices: number[] = [];
  const ring = radialSegs + 1;

  for (let si = 0; si < stations.length; si++) {
    const [zF, wS, hS, yOff, pinchX] = stations[si];
    const z = zF * length;
    const yC = yOff * rad * vScale;
    const rx = rad * wS * pinchX;
    const ry = rad * vScale * hS;

    for (let ri = 0; ri < ring; ri++) {
      const a = (ri / radialSegs) * Math.PI * 2;
      const ca = Math.cos(a);
      const sa = Math.sin(a);
      // Slight sculpted oval flatten on lower belly for B747/A380/A350 realism
      const bellyFlatten = sa < 0 ? 0.94 : 1.0;
      positions.push(ca * rx, yC + sa * ry * bellyFlatten, z);
      uvs.push(ri / radialSegs, si / (stations.length - 1));
    }
  }

  for (let si = 0; si < stations.length - 1; si++) {
    for (let ri = 0; ri < radialSegs; ri++) {
      const a = si * ring + ri;
      const b = a + 1;
      const c = (si + 1) * ring + ri;
      const d = c + 1;
      indices.push(a, c, b);
      indices.push(b, c, d);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

/**
 * Curved multi-pane cockpit windshield (plus unmistakable A350 / A339 / A320neo bandit mask!)
 */
function buildCockpitWindows(
  spec: AircraftSpec,
  length: number,
  rad: number,
  vScale: number,
  bodyY: number,
  glassMat: THREE.Material,
  frameMat: THREE.Material
): THREE.Group {
  const g = new THREE.Group();
  const isB747 = spec.upperDeck === 'b747-hump';
  const isA380 = spec.upperDeck === 'a380-full';
  const isFighter = spec.engineType === 'fighter';

  if (isFighter) {
    const canopy = new THREE.Mesh(new THREE.SphereGeometry(rad * 0.72, 18, 12), glassMat);
    canopy.scale.set(0.68, 0.65, 2.2);
    canopy.position.set(0, bodyY + rad * 0.78, -length * 0.19);
    g.add(canopy);
    return g;
  }

  const baseZ = isB747 ? -length * 0.37 : isA380 ? -length * 0.41 : -length * 0.422;
  const baseY = isB747
    ? bodyY + rad * vScale * 0.88
    : isA380
      ? bodyY + rad * vScale * 0.48
      : bodyY + rad * vScale * 0.34;
  const wrapR = rad * (isB747 ? 0.76 : isA380 ? 0.84 : 0.78);

  // Iconic Airbus curved wrap-around black bandit mask (A350, A330neo, A320neo, A321neo)
  if (spec.cockpitMask) {
    const maskMat = new THREE.MeshPhysicalMaterial({
      color: '#080B12',
      roughness: 0.14,
      metalness: 0.35,
      clearcoat: 1.0,
      side: THREE.DoubleSide,
    });
    const maskGeo = new THREE.CylinderGeometry(
      wrapR * 0.94,
      wrapR * 1.08,
      rad * 0.34,
      24,
      1,
      true,
      Math.PI * 0.54,
      Math.PI * 0.92
    );
    maskGeo.rotateX(Math.PI * 0.14);
    const mask = new THREE.Mesh(maskGeo, maskMat);
    mask.scale.set(1.02, 0.72, 0.86);
    mask.position.set(0, baseY - rad * 0.02, baseZ + rad * 0.36);
    g.add(mask);
  }

  // Individual angled cockpit glass panes wrapping around the nose
  const paneAngles = [-0.62, -0.34, -0.11, 0.11, 0.34, 0.62];
  for (let i = 0; i < paneAngles.length; i++) {
    const ang = paneAngles[i];
    const pw = i === 2 || i === 3 ? rad * 0.23 : rad * 0.22;
    const ph = rad * 0.17;
    const pane = new THREE.Mesh(new THREE.BoxGeometry(pw, ph, rad * 0.045), glassMat);
    pane.position.set(
      Math.sin(ang) * wrapR * 0.96,
      baseY + Math.cos(ang * 1.2) * rad * 0.02,
      baseZ + (1 - Math.cos(ang)) * rad * 0.78
    );
    pane.rotation.y = -ang;
    pane.rotation.x = -0.32;
    g.add(pane);

    // Subtle crisp metallic window pillar frame
    const pillar = new THREE.Mesh(new THREE.BoxGeometry(rad * 0.024, ph * 1.15, rad * 0.055), frameMat);
    pillar.position.copy(pane.position);
    pillar.position.x += Math.cos(ang) * pw * 0.52;
    pillar.rotation.copy(pane.rotation);
    g.add(pillar);
  }
  return g;
}

/**
 * Curved Airbus A350/A330neo/A320neo blended scimitar sharklet rising smoothly from wingtip
 */
function buildBlendedSharklet(
  height: number,
  tipChord: number,
  thickness: number,
  material: THREE.Material,
  cantRad = 0.28
): THREE.Group {
  const g = new THREE.Group();
  const shape = new THREE.Shape();
  shape.moveTo(0, 0);
  shape.bezierCurveTo(height * 0.24, tipChord * 0.15, height * 0.62, tipChord * 0.72, height * 0.98, tipChord * 1.28);
  shape.lineTo(height * 1.04, tipChord * 1.38);
  shape.lineTo(height * 0.98, tipChord * 0.72);
  shape.bezierCurveTo(height * 0.56, tipChord * 0.22, height * 0.2, tipChord * 0.45, 0, tipChord * 0.92);
  shape.closePath();

  const geo = new THREE.ExtrudeGeometry(shape, {
    depth: Math.max(0.01, thickness * 0.6),
    bevelEnabled: true,
    bevelSegments: 2,
    bevelSize: 0.003,
    bevelThickness: 0.003,
  });
  geo.rotateY(-Math.PI / 2);
  geo.rotateZ(-Math.PI / 2 + cantRad);
  const mesh = new THREE.Mesh(geo, material);
  g.add(mesh);
  return g;
}

/**
 * Swept Boeing 787 / 777-300ER / 747-8 raked wingtip extension
 */
function buildRakedTip(
  extSpan: number,
  rootChord: number,
  sweepZ: number,
  thickness: number,
  material: THREE.Material
): THREE.Mesh {
  const shape = new THREE.Shape();
  shape.moveTo(0, 0);
  shape.quadraticCurveTo(extSpan * 0.52, sweepZ * 0.58, extSpan, sweepZ * 1.5);
  shape.lineTo(extSpan, sweepZ * 1.5 + rootChord * 0.16);
  shape.quadraticCurveTo(extSpan * 0.48, sweepZ * 0.85 + rootChord * 0.58, 0, rootChord);
  shape.closePath();
  const geo = new THREE.ExtrudeGeometry(shape, {
    depth: Math.max(0.008, thickness * 0.58),
    bevelEnabled: true,
    bevelSegments: 2,
    bevelSize: 0.002,
    bevelThickness: 0.003,
  });
  geo.rotateX(Math.PI / 2);
  return new THREE.Mesh(geo, material);
}

/**
 * High-detail sculpted turbofan nacelle matching Trent XWB / GE90 / CF6 / LEAP references
 */
function buildTurbofan(
  radius: number,
  length: number,
  nacelleMat: THREE.Material,
  darkMat: THREE.Material,
  lipMat: THREE.Material,
  bodyMat: THREE.Material,
  options: {
    chevrons: boolean;
    castShadow: boolean;
    includePylon: boolean;
    rearMount?: boolean;
    collarColor?: string;
  }
): THREE.Group {
  const eng = new THREE.Group();

  // Aerodynamic rounded cowling profile via LatheGeometry (thick smooth intake lip + tapered cowl)
  const cowlPts = [
    new THREE.Vector2(radius * 0.86, -length * 0.36),
    new THREE.Vector2(radius * 0.88, -length * 0.48),
    new THREE.Vector2(radius * 0.94, -length * 0.51), // smooth rounded leading lip
    new THREE.Vector2(radius * 0.99, -length * 0.44),
    new THREE.Vector2(radius * 1.03, -length * 0.18),
    new THREE.Vector2(radius * 1.01, length * 0.14),
    new THREE.Vector2(radius * 0.92, length * 0.44),
    new THREE.Vector2(radius * 0.82, length * 0.52),
  ];
  const cowlGeo = new THREE.LatheGeometry(cowlPts, 32);
  cowlGeo.rotateX(Math.PI / 2);
  const cowl = new THREE.Mesh(cowlGeo, nacelleMat);
  cowl.castShadow = options.castShadow;
  eng.add(cowl);

  // Polished metallic intake lip ring (front highlight)
  const lip = new THREE.Mesh(new THREE.TorusGeometry(radius * 0.935, radius * 0.068, 12, 32), lipMat);
  lip.position.z = -length * 0.48;
  eng.add(lip);

  // Optional painted accent collar band right behind intake lip (like SAS A350 blue engine band!)
  if (options.collarColor) {
    const collarGeo = new THREE.CylinderGeometry(radius * 1.015, radius * 0.985, length * 0.15, 28, 1, true);
    collarGeo.rotateX(Math.PI / 2);
    const collar = new THREE.Mesh(
      collarGeo,
      new THREE.MeshPhysicalMaterial({ color: options.collarColor, roughness: 0.28, metalness: 0.32, clearcoat: 0.5 })
    );
    collar.position.z = -length * 0.34;
    eng.add(collar);
  }

  // Inner dark acoustic intake barrel
  const inner = new THREE.Mesh(
    new THREE.CylinderGeometry(radius * 0.86, radius * 0.86, length * 0.24, 24, 1, true),
    darkMat
  );
  inner.rotation.x = Math.PI / 2;
  inner.position.z = -length * 0.34;
  eng.add(inner);

  // Recessed spinning fan face with wide-chord blade texture & white spiral spinner
  const fan = new THREE.Mesh(
    new THREE.CircleGeometry(radius * 0.865, 28),
    new THREE.MeshStandardMaterial({
      map: getFanFaceTexture(),
      roughness: 0.34,
      metalness: 0.72,
    })
  );
  fan.rotation.y = Math.PI;
  fan.position.z = -length * 0.36;
  fan.name = 'engine-fan';
  eng.add(fan);

  // Tapered titanium hot-section core nozzle + polished exhaust cone plug
  const coreMat = new THREE.MeshStandardMaterial({ color: '#334155', metalness: 0.82, roughness: 0.28 });
  const core = new THREE.Mesh(
    new THREE.CylinderGeometry(radius * 0.44, radius * 0.66, length * 0.48, 22),
    coreMat
  );
  core.rotation.x = Math.PI / 2;
  core.position.z = length * 0.46;
  eng.add(core);

  const plug = new THREE.Mesh(new THREE.ConeGeometry(radius * 0.42, length * 0.44, 20), lipMat);
  plug.rotation.x = Math.PI / 2;
  plug.position.z = length * 0.82;
  eng.add(plug);

  // Serrated chevron exhaust teeth ring (787 / 747-8 / 777X / 737 MAX)
  if (options.chevrons) {
    const toothCount = 14;
    const toothGeo = new THREE.ConeGeometry(radius * 0.19, length * 0.18, 3);
    toothGeo.rotateX(Math.PI / 2);
    for (let i = 0; i < toothCount; i++) {
      const a = (i / toothCount) * Math.PI * 2;
      const tooth = new THREE.Mesh(toothGeo, nacelleMat);
      tooth.position.set(Math.cos(a) * radius * 0.86, Math.sin(a) * radius * 0.86, length * 0.54);
      tooth.rotation.z = a;
      eng.add(tooth);
    }
  }

  // Sculpted swept aerodynamic pylon joining seamlessly into wing underside
  if (options.includePylon) {
    if (options.rearMount) {
      const pylon = new THREE.Mesh(new THREE.BoxGeometry(radius * 1.15, radius * 0.28, length * 0.62), bodyMat);
      pylon.position.set(0, 0, length * 0.05);
      eng.add(pylon);
    } else {
      const pShape = new THREE.Shape();
      pShape.moveTo(-length * 0.3, 0);
      pShape.lineTo(length * 0.42, 0);
      pShape.lineTo(length * 0.72, radius * 1.18);
      pShape.lineTo(-length * 0.14, radius * 1.18);
      pShape.closePath();
      const pGeo = new THREE.ExtrudeGeometry(pShape, {
        depth: radius * 0.28,
        bevelEnabled: true,
        bevelSegments: 1,
        bevelSize: radius * 0.04,
        bevelThickness: radius * 0.04,
      });
      pGeo.rotateY(-Math.PI / 2);
      pGeo.translate(radius * 0.14, radius * 0.66, 0);
      const pylon = new THREE.Mesh(pGeo, bodyMat);
      eng.add(pylon);
    }
  }

  return eng;
}

function buildTurbopropNacelle(
  radius: number,
  length: number,
  nacelleMat: THREE.Material,
  darkMat: THREE.Material,
  castShadow: boolean
): THREE.Group {
  const g = new THREE.Group();
  const housing = new THREE.Mesh(new THREE.CylinderGeometry(radius * 0.78, radius * 0.56, length, 16), nacelleMat);
  housing.rotation.x = Math.PI / 2;
  housing.castShadow = castShadow;
  g.add(housing);

  const spinner = new THREE.Mesh(new THREE.ConeGeometry(radius * 0.48, radius * 1.1, 14), darkMat);
  spinner.rotation.x = -Math.PI / 2;
  spinner.position.z = -length * 0.5 - radius * 0.44;
  g.add(spinner);

  const propHub = new THREE.Group();
  propHub.name = 'prop-rotor';
  propHub.position.z = -length * 0.5 - radius * 0.1;
  const bladeSpan = radius * 4.0;
  for (let b = 0; b < 6; b++) {
    const a = (b * Math.PI) / 3;
    const blade = new THREE.Mesh(new THREE.BoxGeometry(bladeSpan * 0.5, radius * 0.16, radius * 0.05), darkMat);
    blade.position.set(Math.cos(a) * bladeSpan * 0.25, Math.sin(a) * bladeSpan * 0.25, 0);
    blade.rotation.z = a;
    propHub.add(blade);
  }
  g.add(propHub);
  return g;
}

/**
 * Multi-part detailed landing gear with chrome oleo piston, diagonal drag brace,
 * open gear bay doors, rubber tires, and recessed silver wheel hubs.
 */
function buildLandingGearBogie(
  x: number,
  z: number,
  gearH: number,
  wheelRadius: number,
  wheelsPerSide: 2 | 4 | 6,
  strutMat: THREE.Material,
  chromeMat: THREE.Material,
  tireMat: THREE.Material,
  doorMat: THREE.Material,
  sideDir: -1 | 0 | 1
): THREE.Group {
  const g = new THREE.Group();
  g.position.set(x, 0, z);

  // Upper outer shock cylinder
  const upperH = gearH * 0.62;
  const upperStrut = new THREE.Mesh(
    new THREE.CylinderGeometry(wheelRadius * 0.34, wheelRadius * 0.3, upperH, 10),
    strutMat
  );
  upperStrut.position.y = wheelRadius + gearH - upperH * 0.5;
  g.add(upperStrut);

  // Lower shiny chrome oleo piston
  const lowerH = gearH * 0.55;
  const oleo = new THREE.Mesh(
    new THREE.CylinderGeometry(wheelRadius * 0.22, wheelRadius * 0.22, lowerH, 10),
    chromeMat
  );
  oleo.position.y = wheelRadius + lowerH * 0.42;
  g.add(oleo);

  // Angled side-stay drag brace
  const brace = new THREE.Mesh(
    new THREE.CylinderGeometry(wheelRadius * 0.12, wheelRadius * 0.12, gearH * 0.85, 6),
    strutMat
  );
  const braceDir = sideDir === 0 ? 0 : -sideDir;
  brace.position.set(braceDir * wheelRadius * 0.9, wheelRadius + gearH * 0.62, sideDir === 0 ? -wheelRadius * 0.8 : 0);
  if (sideDir === 0) brace.rotation.x = 0.42;
  else brace.rotation.z = braceDir * -0.45;
  g.add(brace);

  // Hinged open rectangular gear bay door
  const door = new THREE.Mesh(
    new THREE.BoxGeometry(wheelRadius * 0.14, gearH * 0.64, wheelRadius * (wheelsPerSide >= 4 ? 4.4 : 2.5)),
    doorMat
  );
  door.position.set((sideDir === 0 ? 1 : sideDir) * wheelRadius * 1.4, wheelRadius + gearH * 0.72, 0);
  door.rotation.z = (sideDir === 0 ? 1 : sideDir) * 0.14;
  g.add(door);

  // Bogie longitudinal beam for 4- and 6-wheel trucks
  const pairs = wheelsPerSide / 2;
  const spacingZ = wheelRadius * 2.18;
  if (pairs > 1) {
    const beam = new THREE.Mesh(
      new THREE.BoxGeometry(wheelRadius * 0.48, wheelRadius * 0.34, (pairs - 1) * spacingZ + wheelRadius * 0.9),
      strutMat
    );
    beam.position.y = wheelRadius;
    g.add(beam);
  }

  for (let r = 0; r < pairs; r++) {
    const rz = (r - (pairs - 1) / 2) * spacingZ;
    // Axle
    const axle = new THREE.Mesh(new THREE.CylinderGeometry(wheelRadius * 0.18, wheelRadius * 0.18, wheelRadius * 2.1, 8), chromeMat);
    axle.rotation.z = Math.PI / 2;
    axle.position.set(0, wheelRadius, rz);
    g.add(axle);

    for (const side of [-1, 1]) {
      const wheel = new THREE.Mesh(
        new THREE.CylinderGeometry(wheelRadius, wheelRadius, wheelRadius * 0.68, 16),
        tireMat
      );
      wheel.rotation.z = Math.PI / 2;
      wheel.position.set(side * wheelRadius * 0.88, wheelRadius, rz);
      g.add(wheel);

      // Metallic silver wheel rim hub
      const hub = new THREE.Mesh(
        new THREE.CylinderGeometry(wheelRadius * 0.52, wheelRadius * 0.52, wheelRadius * 0.72, 12),
        chromeMat
      );
      hub.rotation.z = Math.PI / 2;
      hub.position.set(side * wheelRadius * 0.88, wheelRadius, rz);
      g.add(hub);
    }
  }

  return g;
}

/**
 * Builds a high-fidelity, structurally accurate multi-part 3D aircraft model directly
 * matching real-world silhouettes and the user's reference photos/blueprints
 * (A350 bandit mask + scimitar sharklets, B777-300ER chisel tailcone + GE90s + triple bogies,
 * B747 continuous smooth upper-deck hump, A320/A321neo prominent flap-track fairings,
 * A380 oval full double-deck + double-sided wingtip fences + 20-wheel main gear).
 */
export function createDetailedAircraft(
  spec: AircraftSpec,
  color: string,
  selected: boolean,
  options?: { livery?: LiverySpec; showGear?: boolean; castShadow?: boolean; unitScale?: number }
): THREE.Group {
  const group = new THREE.Group();
  const s = (options?.unitScale ?? 1) * AIRCRAFT_UNITS_PER_M;
  const livery = options?.livery;
  const showGear = options?.showGear ?? false;
  const castShadow = options?.castShadow ?? false;

  const bodyColor = livery ? livery.fuselage : color;
  const tailColor = livery ? livery.tail : selected ? '#F59E0B' : '#0B1F4D';
  const engineColor = livery ? livery.engine : selected ? '#F59E0B' : '#E2E8F0';
  const stripeColor = livery ? livery.stripe : '#1F5BFF';
  const bellyColor = livery ? livery.belly : '#CBD5E1';

  const bodyMat = new THREE.MeshPhysicalMaterial({
    color: bodyColor,
    metalness: 0.22,
    roughness: 0.22,
    clearcoat: 0.75,
    clearcoatRoughness: 0.14,
    emissive: selected ? new THREE.Color('#F59E0B') : new THREE.Color('#000000'),
    emissiveIntensity: selected ? 0.28 : 0,
  });
  const wingMat = new THREE.MeshPhysicalMaterial({
    color: bodyColor,
    map: getWingPanelTexture(),
    metalness: 0.28,
    roughness: 0.3,
    clearcoat: 0.45,
  });
  const bellyMat = new THREE.MeshStandardMaterial({
    color: bellyColor,
    metalness: 0.22,
    roughness: 0.38,
  });
  const tailMat = new THREE.MeshPhysicalMaterial({
    color: tailColor,
    metalness: 0.26,
    roughness: 0.26,
    clearcoat: 0.65,
  });
  const stripeMat = new THREE.MeshStandardMaterial({
    color: stripeColor,
    metalness: 0.28,
    roughness: 0.28,
  });
  const nacelleMat = new THREE.MeshPhysicalMaterial({
    color: engineColor,
    metalness: 0.38,
    roughness: 0.24,
    clearcoat: 0.62,
  });
  const chromeMat = new THREE.MeshStandardMaterial({
    color: '#E2E8F0',
    metalness: 0.94,
    roughness: 0.14,
  });
  const strutMat = new THREE.MeshStandardMaterial({
    color: '#CBD5E1',
    metalness: 0.55,
    roughness: 0.35,
  });
  const darkMetalMat = new THREE.MeshStandardMaterial({
    color: '#1E293B',
    metalness: 0.65,
    roughness: 0.36,
  });
  const tireMat = new THREE.MeshStandardMaterial({
    color: '#0B0F17',
    roughness: 0.94,
    metalness: 0.04,
  });
  const glassMat = new THREE.MeshPhysicalMaterial({
    color: spec.cockpitMask ? '#0B1220' : '#0F172A',
    metalness: 0.35,
    roughness: 0.06,
    clearcoat: 1.0,
    emissive: spec.cockpitMask ? '#1E293B' : '#334155',
    emissiveIntensity: 0.18,
  });

  // === HELICOPTER ===
  if (spec.engineType === 'rotor') {
    const len = spec.lengthM * s * 1.4;
    const rad = spec.fuselageWidthM * 0.5 * s * 1.6;
    const cabin = new THREE.Mesh(new THREE.SphereGeometry(rad, 18, 14), bodyMat);
    cabin.scale.set(0.95, 0.88, 1.55);
    cabin.position.set(0, rad * 1.45, -len * 0.08);
    cabin.castShadow = castShadow;
    group.add(cabin);

    const canopy = new THREE.Mesh(new THREE.SphereGeometry(rad * 0.82, 14, 10), glassMat);
    canopy.scale.set(1.02, 0.72, 0.78);
    canopy.position.set(0, rad * 1.58, -len * 0.22);
    group.add(canopy);

    const boom = new THREE.Mesh(new THREE.CylinderGeometry(rad * 0.18, rad * 0.34, len * 0.68, 12), bodyMat);
    boom.rotation.x = Math.PI / 2;
    boom.position.set(0, rad * 1.5, len * 0.32);
    group.add(boom);

    const fin = new THREE.Mesh(new THREE.BoxGeometry(rad * 0.14, rad * 1.25, rad * 0.75), tailMat);
    fin.position.set(0, rad * 1.98, len * 0.63);
    group.add(fin);

    const rotorHub = new THREE.Group();
    rotorHub.name = 'heli-rotor';
    rotorHub.position.set(0, rad * 2.52, -len * 0.05);
    const bladeLen = spec.engineDiameterM * s * 1.35;
    for (let b = 0; b < 4; b++) {
      const blade = new THREE.Mesh(new THREE.BoxGeometry(bladeLen, 0.018, rad * 0.22), darkMetalMat);
      blade.rotation.y = (b * Math.PI) / 2;
      rotorHub.add(blade);
    }
    group.add(rotorHub);

    for (const side of [-1, 1]) {
      const skid = new THREE.Mesh(new THREE.BoxGeometry(0.032, 0.032, len * 0.56), darkMetalMat);
      skid.position.set(side * rad * 0.82, 0.025, -len * 0.06);
      group.add(skid);
      for (const z of [-len * 0.18, len * 0.08]) {
        const strut = new THREE.Mesh(new THREE.BoxGeometry(0.025, rad * 0.95, 0.025), darkMetalMat);
        strut.position.set(side * rad * 0.68, rad * 0.5, z);
        strut.rotation.z = side * 0.2;
        group.add(strut);
      }
    }
    group.userData.spec = spec;
    return group;
  }

  // Exact metric dimensions converted to scene units
  const length = spec.lengthM * s;
  const spanHalf = spec.wingspanM * 0.5 * s;
  const fuseW = spec.fuselageWidthM * s;
  const fuseH = spec.fuselageHeightM * s;
  const rad = Math.max(0.035, fuseW * 0.5);
  const vScale = Math.max(0.82, fuseH / Math.max(0.01, fuseW));
  const tailHeight = spec.tailHeightM * s;
  const isFighter = spec.engineType === 'fighter';
  const isPiston = spec.engineType === 'piston';
  const isTurboprop = spec.engineType === 'turboprop';
  const isHeavy = spec.lengthM >= 55;
  const isA380 = spec.upperDeck === 'a380-full';
  const isB747 = spec.upperDeck === 'b747-hump';

  const gearH = showGear ? Math.max(0.09, fuseH * (isHeavy ? 0.58 : 0.52)) : 0.06;
  const bodyY = rad * vScale + gearH;

  // === 1. SCULPTED MULTI-STATION FUSELAGE (EXACT HUMP / OVAL / CHISEL / NOSE) ===
  const fuseGeo = buildSculptedFuselage(spec, length, rad, vScale, isPiston ? 18 : 30);
  const fuselage = new THREE.Mesh(fuseGeo, bodyMat);
  fuselage.position.set(0, bodyY, 0);
  fuselage.castShadow = castShadow;
  fuselage.receiveShadow = true;
  group.add(fuselage);

  // Iconic upper-deck crown livery band (e.g., KLM sky-blue top over white belly for B747!)
  if (livery?.upperFuselage && !isFighter && !isPiston) {
    const capGeo = buildSculptedFuselage(spec, length * 0.999, rad * 1.008, vScale * 1.008, 28);
    // Tint only vertices above the cheatline
    const pos = capGeo.attributes.position as THREE.BufferAttribute;
    const idx = capGeo.index!;
    const filtered: number[] = [];
    const cutY = isB747 ? rad * vScale * 0.08 : -rad * vScale * 0.02;
    for (let i = 0; i < idx.count; i += 3) {
      const a = idx.getX(i);
      const b = idx.getX(i + 1);
      const c = idx.getX(i + 2);
      if ((pos.getY(a) + pos.getY(b) + pos.getY(c)) / 3 > cutY) {
        filtered.push(a, b, c);
      }
    }
    capGeo.setIndex(filtered);
    const capMat = new THREE.MeshPhysicalMaterial({
      color: livery.upperFuselage,
      metalness: 0.22,
      roughness: 0.22,
      clearcoat: 0.72,
    });
    const cap = new THREE.Mesh(capGeo, capMat);
    cap.position.set(0, bodyY, 0);
    group.add(cap);
  }

  // Painted cheatline stripe wrapping cleanly along fuselage
  if (livery && !isFighter && !isPiston) {
    const stripeGeo = new THREE.CylinderGeometry(rad * 1.012, rad * 1.012, length * 0.58, 24, 1, true);
    stripeGeo.rotateX(Math.PI / 2);
    const stripe = new THREE.Mesh(stripeGeo, stripeMat);
    stripe.scale.set(1.0, vScale * (isB747 ? 0.075 : 0.11), 1);
    stripe.position.set(0, bodyY + (isB747 ? rad * vScale * 0.04 : -rad * vScale * 0.08), -length * 0.02);
    group.add(stripe);
  }

  // Passenger window rows + passenger door outlines (TWO full rows for A380 & B747 hump!)
  if (!isFighter && !isPiston) {
    const mainWinMat = new THREE.MeshBasicMaterial({
      map: getWindowStripTexture(false),
      transparent: true,
      depthWrite: false,
      polygonOffset: true,
      polygonOffsetFactor: -1,
    });
    const upperWinMat = new THREE.MeshBasicMaterial({
      map: getWindowStripTexture(true),
      transparent: true,
      depthWrite: false,
      polygonOffset: true,
      polygonOffsetFactor: -1,
    });

    for (const side of [-1, 1]) {
      const mainLen = isA380 ? length * 0.62 : length * 0.60;
      const winPlane = new THREE.Mesh(new THREE.PlaneGeometry(mainLen, fuseH * 0.19), mainWinMat);
      winPlane.position.set(side * (rad * 1.022), bodyY + fuseH * (isA380 ? -0.02 : 0.10), -length * 0.02);
      winPlane.rotation.y = side === 1 ? Math.PI / 2 : -Math.PI / 2;
      group.add(winPlane);

      if (isA380) {
        const upPlane = new THREE.Mesh(new THREE.PlaneGeometry(length * 0.56, fuseH * 0.17), upperWinMat);
        upPlane.position.set(side * (rad * 0.90), bodyY + fuseH * 0.36, -length * 0.02);
        upPlane.rotation.y = side === 1 ? Math.PI / 2 : -Math.PI / 2;
        group.add(upPlane);
      } else if (isB747) {
        const upPlane = new THREE.Mesh(new THREE.PlaneGeometry(length * 0.23, fuseH * 0.16), upperWinMat);
        upPlane.position.set(side * (rad * 0.92), bodyY + fuseH * 0.43, -length * 0.22);
        upPlane.rotation.y = side === 1 ? Math.PI / 2 : -Math.PI / 2;
        group.add(upPlane);
      }
    }
  }

  // Sculpted cockpit windows & optional A350/A339/A320neo black bandit mask
  group.add(buildCockpitWindows(spec, length, rad, vScale, bodyY, glassMat, strutMat));

  // Dorsal SATCOM dome + VHF antennas + belly beacon fairing
  if (!isFighter && !isPiston && !isTurboprop) {
    const dorsalY = bodyY + rad * vScale * (isB747 ? 1.15 : isA380 ? 1.18 : 1.02);
    const ant = new THREE.Mesh(new THREE.BoxGeometry(0.014, fuseH * 0.11, length * 0.026), bodyMat);
    ant.position.set(0, dorsalY, -length * 0.14);
    group.add(ant);
    const sat = new THREE.Mesh(new THREE.SphereGeometry(fuseW * 0.13, 12, 8), bodyMat);
    sat.scale.set(0.75, 0.4, 1.9);
    sat.position.set(0, dorsalY - fuseH * 0.02, length * 0.12);
    group.add(sat);
  }

  // === 2. AIRFOIL-LOFTED SWEPT WINGS + YEHUDI CRANK + FLAP-TRACK CANOES + WINGTIPS ===
  const wingYOffset =
    spec.wingMount === 'high'
      ? bodyY + rad * vScale * 0.62
      : spec.wingMount === 'mid'
        ? bodyY
        : bodyY - rad * vScale * 0.36;
  const rootChord = length * (isFighter ? 0.42 : isPiston ? 0.17 : isA380 ? 0.24 : isHeavy ? 0.22 : 0.21);
  const tipChord =
    rootChord * (isFighter ? 0.22 : isPiston || isTurboprop ? 0.56 : spec.wingletStyle === 'raked' ? 0.14 : 0.22);
  const sweepZ = Math.tan(THREE.MathUtils.degToRad(spec.wingSweepDeg)) * spanHalf;
  const rootThick = Math.max(0.022, rootChord * (isFighter ? 0.045 : 0.115));
  const tipThick = Math.max(0.01, tipChord * (isFighter ? 0.04 : 0.095));
  const isCompositeFlex = ['A359', 'A35K', 'B788', 'B789', 'B78X', 'B779'].includes(spec.typeCode);
  const dihedral = spec.wingMount === 'high' ? (isTurboprop ? -0.02 : -0.045) : isCompositeFlex ? 0.09 : 0.068;
  const flexAmount = isCompositeFlex ? 0.045 : 0.012;
  const wingRootZ = isFighter ? -length * 0.05 : isA380 ? -length * 0.12 : -length * 0.11;

  for (const side of [-1, 1] as const) {
    const wGeo = buildAirfoilWing({
      spanHalf,
      rootChord,
      tipChord,
      sweepZ,
      rootThick,
      tipThick,
      side,
      dihedralRad: dihedral,
      flexAmount,
      yehudiKink: isFighter || isPiston ? 0 : isA380 ? 0.34 : isHeavy ? 0.24 : 0.16,
    });
    const wing = new THREE.Mesh(wGeo, wingMat);
    wing.position.set(0, wingYOffset, wingRootZ);
    wing.castShadow = castShadow;
    wing.receiveShadow = true;
    group.add(wing);

    // Sculpted wing-body belly fairing blister
    if (side === -1 && spec.wingMount === 'low' && !isPiston) {
      const bellyFairing = new THREE.Mesh(
        new THREE.SphereGeometry(fuseW * 0.62, 18, 12),
        bellyMat
      );
      bellyFairing.scale.set(1.02, (fuseH * 0.28) / (fuseW * 0.62), (rootChord * 0.88) / (fuseW * 0.62));
      bellyFairing.position.set(0, wingYOffset - rootThick * 0.16, wingRootZ + rootChord * 0.56);
      group.add(bellyFairing);
    }

    // Prominent tapered flap-track canoe fairings protruding below wing trailing edge (A320/A321neo, B777, A350, A380!)
    if (spec.flapTrackFairings > 0) {
      const count = spec.flapTrackFairings;
      for (let f = 1; f <= count; f++) {
        const t = 0.16 + (f - 0.65) * (0.64 / Math.max(1, count));
        const fx = side * spanHalf * t;
        const fy =
          wingYOffset + Math.sin(dihedral) * t * spanHalf + flexAmount * spanHalf * Math.pow(t, 2.3) - rootThick * 0.55;
        const kinkBoost = t < 0.34 ? 1 - t / 0.34 : 0;
        const localChord =
          rootChord +
          (tipChord - rootChord) * Math.pow(t, 0.92) +
          rootChord * (isHeavy ? 0.24 : 0.16) * kinkBoost * 0.45;
        const fz = wingRootZ + sweepZ * t + localChord * 0.94;
        const canoeLen = localChord * (0.48 - t * 0.16);
        const canoeR = Math.max(0.016, rootThick * (0.28 - t * 0.08));
        const canoe = new THREE.Mesh(
          new THREE.ConeGeometry(canoeR, canoeLen, 8),
          bellyMat
        );
        canoe.rotation.x = Math.PI / 2;
        canoe.position.set(fx, fy, fz);
        group.add(canoe);
        // Rounded front nose cap on canoe
        const cap = new THREE.Mesh(new THREE.SphereGeometry(canoeR * 0.98, 8, 6), bellyMat);
        cap.position.set(fx, fy, fz - canoeLen * 0.48);
        group.add(cap);
      }
    }

    // Authentic wingtips matching exact reference photos/blueprints
    const tipX = side * spanHalf;
    const tipY = wingYOffset + Math.sin(dihedral) * spanHalf + flexAmount * spanHalf;
    const tipZ = wingRootZ + sweepZ;

    if (isA380) {
      // Iconic Airbus A380 vertical DOUBLE-SIDED wingtip fence!
      const fenceH = spanHalf * 0.11;
      const fence = new THREE.Mesh(
        new THREE.BoxGeometry(Math.max(0.014, tipThick * 0.7), fenceH, tipChord * 1.1),
        tailMat
      );
      fence.position.set(tipX, tipY + fenceH * 0.16, tipZ + tipChord * 0.56);
      group.add(fence);
      // Lower fence nub
      const lowerFence = new THREE.Mesh(
        new THREE.BoxGeometry(Math.max(0.014, tipThick * 0.7), fenceH * 0.44, tipChord * 0.85),
        tailMat
      );
      lowerFence.position.set(tipX, tipY - fenceH * 0.24, tipZ + tipChord * 0.62);
      group.add(lowerFence);
    } else if (spec.wingletStyle === 'sharklet' || spec.wingletStyle === 'cant') {
      const wH = spanHalf * (spec.wingletStyle === 'cant' ? 0.19 : 0.145);
      const wl = buildBlendedSharklet(wH, tipChord, tipThick, tailMat, spec.wingletStyle === 'cant' ? 0.34 : 0.2);
      wl.scale.x = side;
      wl.position.set(tipX, tipY, tipZ);
      group.add(wl);
    } else if (spec.wingletStyle === 'raked') {
      const extSpan = spanHalf * 0.17;
      const raked = buildRakedTip(extSpan, tipChord, sweepZ * 0.24, tipThick, bodyMat);
      raked.scale.x = side;
      raked.position.set(tipX, tipY, tipZ);
      raked.rotation.z = side * (dihedral + 0.08);
      group.add(raked);
    } else if (spec.wingletStyle === 'split') {
      const wH = spanHalf * 0.135;
      const upperWl = buildBlendedSharklet(wH, tipChord * 0.95, tipThick, tailMat, 0.26);
      upperWl.scale.x = side;
      upperWl.position.set(tipX, tipY, tipZ);
      group.add(upperWl);
      const lowerWl = new THREE.Mesh(new THREE.BoxGeometry(0.014, wH * 0.56, tipChord * 0.72), tailMat);
      lowerWl.position.set(tipX + side * wH * 0.14, tipY - wH * 0.22, tipZ + tipChord * 0.55);
      lowerWl.rotation.z = side * 0.38;
      group.add(lowerWl);
    }

    // Wingtip nav lights (red port / green starboard)
    const navLight = new THREE.Mesh(
      new THREE.SphereGeometry(Math.max(0.016, s * 0.32), 6, 6),
      new THREE.MeshBasicMaterial({ color: side === -1 ? '#EF4444' : '#22C55E' })
    );
    navLight.position.set(tipX, tipY, wingRootZ + sweepZ + 0.01);
    group.add(navLight);
  }

  // === 3. SCULPTED TURBOFAN ENGINES (STAGGERED QUADS, HUGE GE90 TWINS, COLLARS, CHEVRONS) ===
  const engR = Math.max(0.032, spec.engineDiameterM * 0.5 * s);
  const engLen = Math.max(0.14, engR * (isTurboprop ? 3.2 : spec.typeCode.startsWith('B77') ? 3.2 : 2.95));

  if (spec.engineMount === 'underwing') {
    const stations = spec.engineCount === 4 ? [-0.62, -0.32, 0.32, 0.62] : [-0.33, 0.33];
    for (const rel of stations) {
      const absRel = Math.abs(rel);
      const ex = rel * spanHalf;
      const wingHAtX =
        wingYOffset + Math.sin(dihedral) * (absRel * spanHalf) + flexAmount * spanHalf * Math.pow(absRel, 2.3);
      const leadingZ = wingRootZ + sweepZ * absRel;
      if (isTurboprop) {
        const nac = buildTurbopropNacelle(engR, engLen, nacelleMat, darkMetalMat, castShadow);
        nac.position.set(ex, wingHAtX - engR * 0.35, leadingZ + engLen * 0.14);
        group.add(nac);
      } else {
        const nac = buildTurbofan(engR, engLen, nacelleMat, darkMetalMat, chromeMat, bodyMat, {
          chevrons: spec.chevrons,
          castShadow,
          includePylon: true,
          collarColor: livery?.engineCollar,
        });
        // Realistic inboard-forward stagger on 4-engine jets (B747/A380)
        const forwardPush = spec.engineCount === 4 ? (absRel < 0.4 ? -engLen * 0.24 : -engLen * 0.12) : -engLen * 0.2;
        nac.position.set(ex, wingHAtX - engR * 1.28, leadingZ + forwardPush);
        group.add(nac);
      }
    }
  } else if (spec.engineMount === 'trijet') {
    for (const rel of [-0.35, 0.35]) {
      const ex = rel * spanHalf;
      const leadingZ = wingRootZ + sweepZ * Math.abs(rel);
      const wingHAtX = wingYOffset + Math.sin(dihedral) * Math.abs(ex);
      const nac = buildTurbofan(engR, engLen, nacelleMat, darkMetalMat, chromeMat, bodyMat, {
        chevrons: false,
        castShadow,
        includePylon: true,
      });
      nac.position.set(ex, wingHAtX - engR * 1.28, leadingZ - engLen * 0.15);
      group.add(nac);
    }
    const centerEng = buildTurbofan(engR * 0.94, engLen * 1.12, nacelleMat, darkMetalMat, chromeMat, bodyMat, {
      chevrons: false,
      castShadow,
      includePylon: false,
    });
    centerEng.position.set(0, bodyY + rad * vScale * 1.12, length * 0.34);
    group.add(centerEng);
  } else if (spec.engineMount === 'rear') {
    if (isFighter) {
      const offsets = spec.engineCount === 2 ? [-rad * 0.42, rad * 0.42] : [0];
      for (const ox of offsets) {
        const nozzle = new THREE.Mesh(
          new THREE.CylinderGeometry(engR * 0.72, engR * 0.85, engLen * 0.6, 14),
          darkMetalMat
        );
        nozzle.rotation.x = Math.PI / 2;
        nozzle.position.set(ox, bodyY, length * 0.46);
        group.add(nozzle);
        const burner = new THREE.Mesh(
          new THREE.CircleGeometry(engR * 0.6, 12),
          new THREE.MeshBasicMaterial({ color: '#F97316' })
        );
        burner.position.set(ox, bodyY, length * 0.46 + engLen * 0.305);
        group.add(burner);
      }
    } else {
      for (const side of [-1, 1]) {
        const nac = buildTurbofan(engR, engLen, nacelleMat, darkMetalMat, chromeMat, bodyMat, {
          chevrons: false,
          castShadow,
          includePylon: true,
          rearMount: true,
        });
        nac.position.set(side * (rad + engR * 1.18), bodyY + rad * 0.25, length * 0.24);
        group.add(nac);
      }
    }
  } else if (spec.engineMount === 'nose') {
    const spinner = new THREE.Mesh(new THREE.ConeGeometry(rad * 0.28, rad * 0.65, 10), darkMetalMat);
    spinner.rotation.x = -Math.PI / 2;
    spinner.position.set(0, bodyY, length * -0.52);
    group.add(spinner);
    const prop = new THREE.Group();
    prop.name = 'prop-rotor';
    prop.position.set(0, bodyY, length * -0.51);
    const blade = new THREE.Mesh(new THREE.BoxGeometry(spanHalf * 0.48, 0.015, 0.018), darkMetalMat);
    prop.add(blade);
    group.add(prop);
  }

  // === 4. SWEPT TAIL EMPENNAGE (SMOOTH ROOT FILLET + DIHEDRAL AIRFOIL HORIZONTAL STABS) ===
  const finRootY = bodyY + rad * vScale * (isA380 ? 0.56 : 0.48);
  const finH = Math.max(0.18, tailHeight - finRootY + gearH * 0.22);
  const finRootChord = length * (isA380 ? 0.22 : 0.17);
  const finShape = new THREE.Shape();
  finShape.moveTo(0, 0);
  finShape.lineTo(finRootChord, 0);
  finShape.lineTo(finRootChord * 1.18, finH);
  finShape.lineTo(finRootChord * 0.72, finH);
  finShape.quadraticCurveTo(finRootChord * 0.26, finH * 0.35, -finRootChord * 0.14, 0);
  finShape.closePath();

  if (spec.tailType === 'twin-fin') {
    for (const side of [-1, 1]) {
      const fGeo = new THREE.ExtrudeGeometry(finShape, { depth: 0.018, bevelEnabled: false });
      fGeo.rotateY(-Math.PI / 2);
      fGeo.translate(0.009, 0, 0);
      const fin = new THREE.Mesh(fGeo, tailMat);
      fin.position.set(side * rad * 0.72, bodyY + rad * 0.35, length * 0.28);
      fin.rotation.z = side * -0.34;
      group.add(fin);
    }
  } else {
    const finThick = Math.max(0.02, fuseW * 0.11);
    const fGeo = new THREE.ExtrudeGeometry(finShape, {
      depth: finThick,
      bevelEnabled: true,
      bevelSegments: 2,
      bevelSize: finThick * 0.18,
      bevelThickness: finThick * 0.25,
    });
    fGeo.rotateY(-Math.PI / 2);
    fGeo.translate(finThick * 0.5, 0, 0);
    const fin = new THREE.Mesh(fGeo, tailMat);
    fin.position.set(0, finRootY, length * 0.31);
    fin.castShadow = castShadow;
    group.add(fin);
  }

  // Airfoil-sculpted Horizontal Stabilizers
  const hStabY = spec.tailType === 't-tail' ? finRootY + finH * 0.96 : bodyY + rad * vScale * 0.22;
  const hStabZ = spec.tailType === 't-tail' ? length * 0.41 : length * 0.37;
  const hSpan = spanHalf * (spec.tailType === 't-tail' ? 0.34 : 0.38);
  for (const side of [-1, 1] as const) {
    const hGeo = buildAirfoilWing({
      spanHalf: hSpan,
      rootChord: finRootChord * 0.78,
      tipChord: finRootChord * 0.24,
      sweepZ: hSpan * 0.56,
      rootThick: Math.max(0.018, rootThick * 0.46),
      tipThick: Math.max(0.008, tipThick * 0.4),
      side,
      dihedralRad: spec.tailType === 't-tail' ? 0 : 0.10,
      yehudiKink: 0,
      camber: -0.01,
    });
    const stab = new THREE.Mesh(hGeo, wingMat);
    stab.position.set(0, hStabY, hStabZ);
    group.add(stab);
  }

  // === 5. AUTHENTIC MULTI-WHEEL LANDING GEAR (4- & 6-WHEEL BOGIES, BODY TRUCKS, BAY DOORS) ===
  if (showGear) {
    const wheelR = Math.max(0.024, isHeavy ? 0.056 : 0.036);
    // Dual-wheel steerable nose gear
    group.add(
      buildLandingGearBogie(0, -length * 0.35, gearH, wheelR * 0.78, 2, strutMat, chromeMat, tireMat, bodyMat, 0)
    );

    const wingMainWheels: 2 | 4 | 6 =
      spec.typeCode.startsWith('B77') || spec.typeCode === 'A35K' ? 6 : isHeavy ? 4 : 2;
    const wingGearX = Math.max(rad * 1.18, spanHalf * 0.165);
    for (const side of [-1, 1] as const) {
      group.add(
        buildLandingGearBogie(
          side * wingGearX,
          length * 0.03,
          gearH,
          wheelR,
          wingMainWheels,
          strutMat,
          chromeMat,
          tireMat,
          bodyMat,
          side
        )
      );
    }

    // Authentic extra inboard BODY landing gear trucks on A380 (2× 6-wheel!) and B747 (2× 4-wheel!)
    if (isA380 || isB747) {
      const bodyTruckWheels: 4 | 6 = isA380 ? 6 : 4;
      for (const side of [-1, 1] as const) {
        group.add(
          buildLandingGearBogie(
            side * rad * 0.56,
            length * 0.075,
            gearH,
            wheelR,
            bodyTruckWheels,
            strutMat,
            chromeMat,
            tireMat,
            bodyMat,
            side
          )
        );
      }
    }
  }

  // Anti-collision beacon
  const beacon = new THREE.Mesh(
    new THREE.SphereGeometry(Math.max(0.02, s * 0.4), 6, 6),
    new THREE.MeshBasicMaterial({ color: '#EF4444' })
  );
  beacon.position.set(0, bodyY + rad * vScale * (isB747 ? 1.24 : isA380 ? 1.20 : 1.05), -length * 0.04);
  beacon.name = 'beacon';
  group.add(beacon);

  if (selected) {
    const ringRadius = Math.max(spanHalf, length * 0.55) * 1.18;
    const ring = new THREE.Mesh(
      new THREE.TorusGeometry(ringRadius, Math.max(0.045, ringRadius * 0.03), 10, 48),
      new THREE.MeshBasicMaterial({ color: '#F59E0B' })
    );
    ring.rotation.x = Math.PI / 2;
    ring.position.set(0, 0.08, 0);
    ring.name = 'selection-ring';
    group.add(ring);
  }

  group.userData.spec = spec;
  return group;
}
