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
}

/**
 * Metric scale for 3D aircraft models inside the airport diorama.
 * Uses true relative dimensions (length, wingspan, width, engine diameter, tail height)
 * scaled up slightly (~0.046 scene units per real meter) so every aircraft from a
 * 72.7m A380 down to an 8.3m Cessna 172 reads clearly side-by-side at realistic proportions.
 */
export const AIRCRAFT_UNITS_PER_M = 0.048;

let _sharedWindowTex: THREE.CanvasTexture | null = null;
let _sharedFanTex: THREE.CanvasTexture | null = null;

function getWindowStripTexture(): THREE.CanvasTexture {
  if (_sharedWindowTex) return _sharedWindowTex;
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 64;
  const ctx = c.getContext('2d')!;
  ctx.clearRect(0, 0, 512, 64);
  for (let x = 22; x < 490; x += 14) {
    // Skip door gaps
    if (x === 92 || x === 246 || x === 400) continue;
    ctx.fillStyle = '#0F172A';
    ctx.beginPath();
    ctx.roundRect(x, 22, 7, 15, 3.5);
    ctx.fill();
    ctx.fillStyle = 'rgba(254, 240, 138, 0.52)';
    ctx.beginPath();
    ctx.roundRect(x + 1.2, 24, 4.6, 10, 2);
    ctx.fill();
  }
  // Tiny passenger doors
  for (const dx of [88, 242, 396]) {
    ctx.strokeStyle = 'rgba(15, 23, 42, 0.72)';
    ctx.lineWidth = 2;
    ctx.strokeRect(dx, 14, 14, 34);
  }
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  _sharedWindowTex = tex;
  return tex;
}

function getFanFaceTexture(): THREE.CanvasTexture {
  if (_sharedFanTex) return _sharedFanTex;
  const c = document.createElement('canvas');
  c.width = 128;
  c.height = 128;
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = '#0B1220';
  ctx.fillRect(0, 0, 128, 128);
  const cx = 64;
  const cy = 64;
  for (let i = 0; i < 20; i++) {
    const a = (i / 20) * Math.PI * 2;
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(a);
    ctx.fillStyle = i % 2 === 0 ? '#475569' : '#334155';
    ctx.beginPath();
    ctx.moveTo(8, -3);
    ctx.lineTo(58, -8);
    ctx.lineTo(58, 5);
    ctx.lineTo(8, 3);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
  // Center spinner + spiral mark
  ctx.fillStyle = '#1E293B';
  ctx.beginPath();
  ctx.arc(cx, cy, 14, 0, Math.PI * 2);
  ctx.fill();
  ctx.strokeStyle = '#F8FAFC';
  ctx.lineWidth = 3;
  ctx.beginPath();
  ctx.arc(cx, cy, 7, 0.3, Math.PI * 1.4);
  ctx.stroke();
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  _sharedFanTex = tex;
  return tex;
}

function buildSweptWing(
  spanHalf: number,
  rootChord: number,
  tipChord: number,
  sweepZ: number,
  thickness: number
): THREE.ExtrudeGeometry {
  const shape = new THREE.Shape();
  shape.moveTo(0, 0);
  shape.lineTo(spanHalf, sweepZ);
  shape.lineTo(spanHalf, sweepZ + tipChord);
  shape.lineTo(0, rootChord);
  shape.closePath();
  const geo = new THREE.ExtrudeGeometry(shape, {
    depth: thickness,
    bevelEnabled: true,
    bevelSegments: 2,
    bevelSize: Math.max(0.004, thickness * 0.28),
    bevelThickness: Math.max(0.004, thickness * 0.35),
  });
  geo.rotateX(Math.PI / 2);
  return geo;
}

/**
 * Curved Airbus A350/A330neo/A320neo blended scimitar sharklet rising smoothly from wingtip
 */
function buildBlendedSharklet(
  height: number,
  tipChord: number,
  thickness: number,
  material: THREE.Material,
  cantRad = 0.24
): THREE.Group {
  const g = new THREE.Group();
  const shape = new THREE.Shape();
  shape.moveTo(0, 0);
  shape.quadraticCurveTo(height * 0.22, tipChord * 0.25, height * 0.82, tipChord * 1.15);
  shape.lineTo(height * 1.0, tipChord * 1.32);
  shape.lineTo(height * 0.92, tipChord * 0.65);
  shape.quadraticCurveTo(height * 0.38, tipChord * 0.12, 0, tipChord * 0.88);
  shape.closePath();

  const geo = new THREE.ExtrudeGeometry(shape, {
    depth: Math.max(0.01, thickness * 0.65),
    bevelEnabled: true,
    bevelSegments: 1,
    bevelSize: 0.003,
    bevelThickness: 0.003,
  });
  // Rotate so shape X maps to +Y upward with outward cant, and shape Y sweeps aft (+Z)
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
  shape.quadraticCurveTo(extSpan * 0.55, sweepZ * 0.45, extSpan, sweepZ * 1.38);
  shape.lineTo(extSpan, sweepZ * 1.38 + rootChord * 0.18);
  shape.quadraticCurveTo(extSpan * 0.5, sweepZ * 0.72 + rootChord * 0.55, 0, rootChord);
  shape.closePath();
  const geo = new THREE.ExtrudeGeometry(shape, {
    depth: Math.max(0.009, thickness * 0.68),
    bevelEnabled: true,
    bevelSegments: 1,
    bevelSize: 0.002,
    bevelThickness: 0.003,
  });
  geo.rotateX(Math.PI / 2);
  return new THREE.Mesh(geo, material);
}

function buildTurbofan(
  radius: number,
  length: number,
  nacelleMat: THREE.Material,
  darkMat: THREE.Material,
  lipMat: THREE.Material,
  bodyMat: THREE.Material,
  options: { chevrons: boolean; castShadow: boolean; includePylon: boolean; rearMount?: boolean }
): THREE.Group {
  const eng = new THREE.Group();
  // Outer cowling with slight taper
  const cowlGeo = new THREE.CylinderGeometry(radius * 0.94, radius * 1.0, length, 24, 1, true);
  cowlGeo.rotateX(Math.PI / 2);
  const cowl = new THREE.Mesh(cowlGeo, nacelleMat);
  cowl.castShadow = options.castShadow;
  eng.add(cowl);

  // Polished metallic intake lip ring
  const lip = new THREE.Mesh(
    new THREE.TorusGeometry(radius * 0.93, radius * 0.1, 12, 24),
    lipMat
  );
  lip.position.z = -length * 0.48;
  eng.add(lip);

  // Inner acoustic barrel wall
  const inner = new THREE.Mesh(
    new THREE.CylinderGeometry(radius * 0.87, radius * 0.89, length * 0.35, 20, 1, true),
    darkMat
  );
  inner.rotation.x = Math.PI / 2;
  inner.position.z = -length * 0.34;
  eng.add(inner);

  // Dark fan blade disc recessed slightly inside intake
  const fan = new THREE.Mesh(
    new THREE.CircleGeometry(radius * 0.87, 22),
    new THREE.MeshStandardMaterial({
      map: getFanFaceTexture(),
      roughness: 0.4,
      metalness: 0.7,
    })
  );
  fan.rotation.y = Math.PI;
  fan.position.z = -length * 0.38;
  fan.name = 'engine-fan';
  eng.add(fan);

  // Rear exhaust core cone
  const core = new THREE.Mesh(
    new THREE.CylinderGeometry(radius * 0.44, radius * 0.62, length * 0.46, 18),
    darkMat
  );
  core.rotation.x = Math.PI / 2;
  core.position.z = length * 0.42;
  eng.add(core);

  const plug = new THREE.Mesh(
    new THREE.ConeGeometry(radius * 0.44, length * 0.42, 16),
    darkMat
  );
  plug.rotation.x = Math.PI / 2;
  plug.position.z = length * 0.78;
  eng.add(plug);

  // Authentic serrated chevron teeth ring on 787 / 747-8 / 777X / 737 MAX engines
  if (options.chevrons) {
    const toothCount = 12;
    const toothGeo = new THREE.ConeGeometry(radius * 0.22, length * 0.19, 3);
    toothGeo.rotateX(Math.PI / 2);
    for (let i = 0; i < toothCount; i++) {
      const a = (i / toothCount) * Math.PI * 2;
      const tooth = new THREE.Mesh(toothGeo, nacelleMat);
      tooth.position.set(Math.cos(a) * radius * 0.91, Math.sin(a) * radius * 0.91, length * 0.56);
      tooth.rotation.z = a;
      eng.add(tooth);
    }
  }

  // Pylon connecting to wing or rear fuselage
  if (options.includePylon) {
    if (options.rearMount) {
      const pylon = new THREE.Mesh(
        new THREE.BoxGeometry(radius * 1.1, radius * 0.34, length * 0.6),
        bodyMat
      );
      pylon.position.set(0, 0, length * 0.05);
      eng.add(pylon);
    } else {
      const pylon = new THREE.Mesh(
        new THREE.BoxGeometry(radius * 0.28, radius * 1.05, length * 0.72),
        bodyMat
      );
      pylon.position.set(0, radius * 1.02, length * 0.08);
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
  const housing = new THREE.Mesh(
    new THREE.CylinderGeometry(radius * 0.78, radius * 0.6, length, 12),
    nacelleMat
  );
  housing.rotation.x = Math.PI / 2;
  housing.castShadow = castShadow;
  g.add(housing);

  const spinner = new THREE.Mesh(
    new THREE.ConeGeometry(radius * 0.48, radius * 1.05, 10),
    darkMat
  );
  spinner.rotation.x = -Math.PI / 2;
  spinner.position.z = -length * 0.5 - radius * 0.42;
  g.add(spinner);

  // 4-blade spinning prop hub
  const propHub = new THREE.Group();
  propHub.name = 'prop-rotor';
  propHub.position.z = -length * 0.5 - radius * 0.1;
  const bladeSpan = radius * 3.8;
  for (let b = 0; b < 4; b++) {
    const blade = new THREE.Mesh(
      new THREE.BoxGeometry(bladeSpan * 0.5, radius * 0.19, radius * 0.06),
      darkMat
    );
    blade.position.set(Math.cos((b * Math.PI) / 2) * bladeSpan * 0.25, Math.sin((b * Math.PI) / 2) * bladeSpan * 0.25, 0);
    blade.rotation.z = (b * Math.PI) / 2;
    propHub.add(blade);
  }
  g.add(propHub);
  return g;
}

function buildLandingGearBogie(
  x: number,
  z: number,
  gearH: number,
  wheelRadius: number,
  wheelsPerSide: 2 | 4 | 6,
  strutMat: THREE.Material,
  tireMat: THREE.Material
): THREE.Group {
  const g = new THREE.Group();
  g.position.set(x, 0, z);
  const strut = new THREE.Mesh(
    new THREE.CylinderGeometry(wheelRadius * 0.34, wheelRadius * 0.28, gearH + wheelRadius, 8),
    strutMat
  );
  strut.position.y = gearH * 0.5 + wheelRadius * 0.5;
  g.add(strut);

  const pairs = wheelsPerSide / 2;
  const spacingZ = wheelRadius * 2.15;
  for (let r = 0; r < pairs; r++) {
    const rz = (r - (pairs - 1) / 2) * spacingZ;
    for (const side of [-1, 1]) {
      const wheel = new THREE.Mesh(
        new THREE.CylinderGeometry(wheelRadius, wheelRadius, wheelRadius * 0.65, 10),
        tireMat
      );
      wheel.rotation.z = Math.PI / 2;
      wheel.position.set(side * wheelRadius * 0.85, wheelRadius, rz);
      g.add(wheel);
    }
  }
  return g;
}

/**
 * Builds a truly proportional, multi-part 3D aircraft model directly from ICAO `AircraftSpec`.
 * Nose faces -Z, grounded at y = 0 when `showGear` is enabled.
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
  const engineColor = livery ? livery.engine : selected ? '#F59E0B' : '#CBD5E1';
  const stripeColor = livery ? livery.stripe : '#1F5BFF';
  const bellyColor = livery ? livery.belly : color;

  const bodyMat = new THREE.MeshPhysicalMaterial({
    color: bodyColor,
    metalness: 0.24,
    roughness: 0.26,
    clearcoat: 0.6,
    clearcoatRoughness: 0.18,
    emissive: selected ? new THREE.Color('#F59E0B') : new THREE.Color('#000000'),
    emissiveIntensity: selected ? 0.28 : 0,
  });
  const bellyMat = new THREE.MeshStandardMaterial({
    color: bellyColor,
    metalness: 0.22,
    roughness: 0.38,
  });
  const tailMat = new THREE.MeshStandardMaterial({
    color: tailColor,
    metalness: 0.3,
    roughness: 0.34,
  });
  const stripeMat = new THREE.MeshStandardMaterial({
    color: stripeColor,
    metalness: 0.3,
    roughness: 0.3,
  });
  const nacelleMat = new THREE.MeshPhysicalMaterial({
    color: engineColor,
    metalness: 0.45,
    roughness: 0.26,
    clearcoat: 0.45,
  });
  const chromeMat = new THREE.MeshStandardMaterial({
    color: '#E2E8F0',
    metalness: 0.9,
    roughness: 0.16,
  });
  const darkMetalMat = new THREE.MeshStandardMaterial({
    color: '#1E293B',
    metalness: 0.65,
    roughness: 0.38,
  });
  const tireMat = new THREE.MeshStandardMaterial({
    color: '#0F172A',
    roughness: 0.92,
    metalness: 0.05,
  });
  const glassMat = new THREE.MeshPhysicalMaterial({
    color: spec.cockpitMask ? '#0F172A' : '#60A5FA',
    metalness: 0.25,
    roughness: 0.08,
    clearcoat: 1.0,
    emissive: spec.cockpitMask ? '#1E293B' : '#38BDF8',
    emissiveIntensity: spec.cockpitMask ? 0.12 : 0.28,
  });

  // === HELICOPTER ===
  if (spec.engineType === 'rotor') {
    const len = spec.lengthM * s * 1.4;
    const rad = (spec.fuselageWidthM * 0.5) * s * 1.6;
    const cabin = new THREE.Mesh(new THREE.SphereGeometry(rad, 16, 12), bodyMat);
    cabin.scale.set(0.95, 0.88, 1.55);
    cabin.position.set(0, rad * 1.45, -len * 0.08);
    cabin.castShadow = castShadow;
    group.add(cabin);

    const canopy = new THREE.Mesh(new THREE.SphereGeometry(rad * 0.82, 12, 10), glassMat);
    canopy.scale.set(1.02, 0.72, 0.78);
    canopy.position.set(0, rad * 1.58, -len * 0.22);
    group.add(canopy);

    const boom = new THREE.Mesh(new THREE.CylinderGeometry(rad * 0.18, rad * 0.34, len * 0.68, 10), bodyMat);
    boom.rotation.x = Math.PI / 2;
    boom.position.set(0, rad * 1.5, len * 0.32);
    group.add(boom);

    const fin = new THREE.Mesh(new THREE.BoxGeometry(rad * 0.14, rad * 1.25, rad * 0.75), tailMat);
    fin.position.set(0, rad * 1.98, len * 0.63);
    group.add(fin);

    // Main rotor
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

    // Landing skids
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
  const spanHalf = (spec.wingspanM * 0.5) * s;
  const fuseW = spec.fuselageWidthM * s;
  const fuseH = spec.fuselageHeightM * s;
  const rad = Math.max(0.035, fuseW * 0.5);
  const vScale = Math.max(0.82, fuseH / Math.max(0.01, fuseW));
  const tailHeight = spec.tailHeightM * s;
  const isFighter = spec.engineType === 'fighter';
  const isPiston = spec.engineType === 'piston';
  const isTurboprop = spec.engineType === 'turboprop';
  const isHeavy = spec.lengthM >= 55;

  const gearH = showGear ? Math.max(0.08, fuseH * (isHeavy ? 0.56 : 0.48)) : 0.06;
  const bodyY = rad * vScale + gearH;

  // === 1. SCULPTED LATHE FUSELAGE (TRUE LENGTH & NOSE PROFILE) ===
  const noseTip = spec.noseShape === 'pointed' ? -0.52 : spec.noseShape === 'sleek' ? -0.51 : -0.49;
  const lathePts = [
    new THREE.Vector2(0.001, length * noseTip),
    new THREE.Vector2(rad * (spec.noseShape === 'blunt' ? 0.46 : 0.28), length * (noseTip + 0.035)),
    new THREE.Vector2(rad * 0.68, length * -0.41),
    new THREE.Vector2(rad * 0.94, length * -0.32),
    new THREE.Vector2(rad, length * -0.22),
    new THREE.Vector2(rad, length * 0.23),
    new THREE.Vector2(rad * 0.88, length * 0.34),
    new THREE.Vector2(rad * 0.56, length * 0.44),
    new THREE.Vector2(rad * 0.22, length * 0.5),
    new THREE.Vector2(0.001, length * 0.52),
  ];
  const fuseGeo = new THREE.LatheGeometry(lathePts, isPiston ? 14 : 22);
  fuseGeo.rotateX(Math.PI / 2);
  const fuselage = new THREE.Mesh(fuseGeo, bodyMat);
  fuselage.scale.set(1, vScale, 1);
  fuselage.position.set(0, bodyY, 0);
  fuselage.castShadow = castShadow;
  fuselage.receiveShadow = true;
  group.add(fuselage);

  // Subtle lower fuselage belly accent for painted liveries
  if (livery && !isFighter && !isPiston) {
    const bellyGeo = new THREE.CylinderGeometry(rad * 0.99, rad * 0.99, length * 0.44, 16, 1, false, Math.PI * 0.12, Math.PI * 0.76);
    bellyGeo.rotateX(Math.PI / 2);
    bellyGeo.rotateZ(Math.PI / 2);
    const belly = new THREE.Mesh(bellyGeo, bellyMat);
    belly.scale.set(1.01, vScale * 0.46, 1);
    belly.position.set(0, bodyY - rad * vScale * 0.52, 0.01 * length);
    group.add(belly);

    const stripeGeo = new THREE.CylinderGeometry(rad * 1.015, rad * 1.015, length * 0.52, 18, 1, true);
    stripeGeo.rotateX(Math.PI / 2);
    const stripe = new THREE.Mesh(stripeGeo, stripeMat);
    stripe.scale.set(1.005, vScale * 0.18, 1);
    stripe.position.set(0, bodyY - rad * vScale * 0.1, 0);
    group.add(stripe);
  }

  // Passenger window rows (upper + main deck for A380, single row for other airliners)
  if (!isFighter && !isPiston) {
    const winTex = getWindowStripTexture();
    const winMat = new THREE.MeshBasicMaterial({
      map: winTex,
      transparent: true,
      depthWrite: false,
    });
    const rows = spec.upperDeck === 'a380-full' ? [0.16, 0.52] : [0.18];
    for (const rowY of rows) {
      for (const side of [-1, 1]) {
        const winPlane = new THREE.Mesh(new THREE.PlaneGeometry(length * 0.54, fuseH * 0.13), winMat);
        winPlane.position.set(side * (rad * 1.02), bodyY + fuseH * rowY, -length * 0.01);
        winPlane.rotation.y = side === 1 ? Math.PI / 2 : -Math.PI / 2;
        group.add(winPlane);
      }
    }
  }

  // Double-deck silhouette: B747 hump vs A380 full upper deck
  if (spec.upperDeck === 'b747-hump') {
    const hump = new THREE.Mesh(new THREE.CylinderGeometry(rad * 0.68, rad * 0.84, length * 0.34, 16), bodyMat);
    hump.rotation.x = Math.PI / 2;
    hump.scale.set(0.92, 1, 0.72);
    hump.position.set(0, bodyY + rad * vScale * 0.66, -length * 0.22);
    hump.castShadow = castShadow;
    group.add(hump);
  } else if (spec.upperDeck === 'a380-full') {
    const upper = new THREE.Mesh(new THREE.CylinderGeometry(rad * 0.78, rad * 0.86, length * 0.6, 18), bodyMat);
    upper.rotation.x = Math.PI / 2;
    upper.scale.set(0.94, 1, 0.74);
    upper.position.set(0, bodyY + rad * vScale * 0.56, -length * 0.04);
    upper.castShadow = castShadow;
    group.add(upper);
  }

  // Cockpit windshield (with wrap-around curved A350 / A330neo / A320neo black bandit mask!)
  const cockpitZ = spec.upperDeck === 'b747-hump' ? -length * 0.34 : -length * 0.395;
  const cockpitY = spec.upperDeck === 'b747-hump' ? bodyY + rad * vScale * 0.92 : bodyY + rad * vScale * (spec.upperDeck === 'a380-full' ? 0.62 : 0.44);
  if (spec.cockpitMask) {
    // Wrap-around curved visor mask hugging the tapered nose contour
    const visorGeo = new THREE.CylinderGeometry(rad * 0.72, rad * 0.85, rad * 0.46, 18, 1, false, Math.PI * 0.62, Math.PI * 0.76);
    visorGeo.rotateX(Math.PI * 0.14);
    const visor = new THREE.Mesh(visorGeo, new THREE.MeshPhysicalMaterial({ color: '#090D16', roughness: 0.18, metalness: 0.35, clearcoat: 0.9 }));
    visor.scale.set(0.97, 0.78, 0.84);
    visor.position.set(0, cockpitY - rad * 0.02, cockpitZ + rad * 0.18);
    group.add(visor);
  }
  const cockpit = new THREE.Mesh(new THREE.SphereGeometry(rad * (isFighter ? 0.78 : 0.62), 16, 12), glassMat);
  cockpit.scale.set(isFighter ? 0.68 : 0.9, isFighter ? 0.65 : 0.28, isFighter ? 2.1 : 0.68);
  cockpit.position.set(0, isFighter ? bodyY + rad * 0.78 : cockpitY + rad * 0.02, isFighter ? -length * 0.19 : cockpitZ - rad * 0.08);
  group.add(cockpit);

  // Subtle dorsal SATCOM / VHF antennas on airliners for close-up realism
  if (!isFighter && !isPiston && !isTurboprop) {
    const ant = new THREE.Mesh(new THREE.BoxGeometry(0.014, fuseH * 0.12, length * 0.03), bodyMat);
    ant.position.set(0, bodyY + rad * vScale * (spec.upperDeck !== 'none' ? 1.48 : 1.02), -length * 0.16);
    group.add(ant);
    const sat = new THREE.Mesh(new THREE.SphereGeometry(fuseW * 0.14, 10, 8), bodyMat);
    sat.scale.set(0.75, 0.42, 1.9);
    sat.position.set(0, bodyY + rad * vScale * (spec.upperDeck !== 'none' ? 1.45 : 0.98), length * 0.12);
    group.add(sat);
  }

  // === 2. WINGS (TRUE SPAN, SWEEP, MOUNT HEIGHT, FLAP FAIRINGS, CURVED WINGLETS) ===
  const wingYOffset =
    spec.wingMount === 'high'
      ? bodyY + rad * vScale * 0.62
      : spec.wingMount === 'mid'
        ? bodyY
        : bodyY - rad * vScale * 0.38;
  const rootChord = length * (isFighter ? 0.42 : isPiston ? 0.17 : isHeavy ? 0.21 : 0.22);
  const tipChord = rootChord * (isFighter ? 0.22 : isPiston || isTurboprop ? 0.56 : spec.wingletStyle === 'raked' ? 0.18 : 0.25);
  const sweepZ = Math.tan(THREE.MathUtils.degToRad(spec.wingSweepDeg)) * spanHalf;
  const wingThickness = Math.max(0.015, rootChord * (isFighter ? 0.04 : 0.065));
  const isFlexibleComposite = ['A359', 'A35K', 'B788', 'B789', 'B78X', 'B779'].includes(spec.typeCode);
  const dihedral = spec.wingMount === 'high' ? (isTurboprop ? -0.02 : -0.045) : isFlexibleComposite ? 0.095 : 0.065;
  const wingRootZ = isFighter ? -length * 0.05 : -length * 0.1;

  for (const side of [-1, 1]) {
    const wGeo = buildSweptWing(spanHalf, rootChord, tipChord, sweepZ, wingThickness);
    const wing = new THREE.Mesh(wGeo, bodyMat);
    wing.scale.x = side;
    wing.position.set(0, wingYOffset, wingRootZ);
    wing.rotation.z = side * dihedral;
    wing.castShadow = castShadow;
    wing.receiveShadow = true;
    group.add(wing);

    // Wing-body fairing belly blister for low-wing airliners
    if (side === -1 && spec.wingMount === 'low' && !isPiston) {
      const bellyFairing = new THREE.Mesh(
        new THREE.BoxGeometry(fuseW * 1.12, fuseH * 0.28, rootChord * 1.25),
        bellyMat
      );
      bellyFairing.position.set(0, wingYOffset - wingThickness * 0.5, wingRootZ + rootChord * 0.48);
      group.add(bellyFairing);
    }

    // Flap track fairing canoes beneath swept wings
    if (spec.flapTrackFairings > 0) {
      for (let f = 1; f <= spec.flapTrackFairings; f++) {
        const t = f / (spec.flapTrackFairings + 1.1);
        const fx = side * spanHalf * t;
        const fy = wingYOffset + Math.sin(dihedral) * spanHalf * t - wingThickness * 1.2;
        const fz = wingRootZ + sweepZ * t + (rootChord + (tipChord - rootChord) * t) * 0.92;
        const canoe = new THREE.Mesh(
          new THREE.CylinderGeometry(wingThickness * 0.45, wingThickness * 0.18, rootChord * 0.34, 6),
          bodyMat
        );
        canoe.rotation.x = Math.PI / 2;
        canoe.position.set(fx, fy, fz);
        group.add(canoe);
      }
    }

    // Accurate sculpted winglet / curved Airbus blended sharklet / raked tip / split-scimitar
    const tipX = side * spanHalf;
    const tipY = wingYOffset + Math.sin(dihedral) * spanHalf;
    const tipZ = wingRootZ + sweepZ;
    if (spec.wingletStyle === 'sharklet' || spec.wingletStyle === 'cant') {
      const wH = spanHalf * (spec.wingletStyle === 'cant' ? 0.17 : 0.14);
      const wl = buildBlendedSharklet(wH, tipChord, wingThickness, tailMat, spec.wingletStyle === 'cant' ? 0.32 : 0.18);
      wl.scale.x = side;
      wl.position.set(tipX, tipY, tipZ);
      group.add(wl);
    } else if (spec.wingletStyle === 'raked') {
      const extSpan = spanHalf * 0.16;
      const raked = buildRakedTip(extSpan, tipChord, sweepZ * 0.24, wingThickness, bodyMat);
      raked.scale.x = side;
      raked.position.set(tipX, tipY, tipZ);
      raked.rotation.z = side * (dihedral + 0.12);
      group.add(raked);
    } else if (spec.wingletStyle === 'split') {
      const wH = spanHalf * 0.13;
      const upperWl = buildBlendedSharklet(wH, tipChord * 0.95, wingThickness, tailMat, 0.26);
      upperWl.scale.x = side;
      upperWl.position.set(tipX, tipY, tipZ);
      group.add(upperWl);
      const lowerWl = new THREE.Mesh(new THREE.BoxGeometry(0.014, wH * 0.56, tipChord * 0.72), tailMat);
      lowerWl.position.set(tipX + side * wH * 0.14, tipY - wH * 0.22, tipZ + tipChord * 0.55);
      lowerWl.rotation.z = side * 0.38;
      group.add(lowerWl);
    }

    // Nav lights (red port / green starboard)
    const navLight = new THREE.Mesh(
      new THREE.SphereGeometry(Math.max(0.018, s * 0.35), 6, 6),
      new THREE.MeshBasicMaterial({ color: side === -1 ? '#EF4444' : '#22C55E' })
    );
    navLight.position.set(tipX, tipY, wingRootZ + sweepZ + 0.01);
    group.add(navLight);
  }

  // === 3. ENGINES (EXACT COUNT, DIAMETER, MOUNT & PROPS/FANS) ===
  const engR = Math.max(0.032, (spec.engineDiameterM * 0.5) * s);
  const engLen = Math.max(0.14, engR * (isTurboprop ? 3.2 : 2.9));

  if (spec.engineMount === 'underwing') {
    const stations = spec.engineCount === 4 ? [-0.62, -0.32, 0.32, 0.62] : [-0.34, 0.34];
    for (const rel of stations) {
      const absRel = Math.abs(rel);
      const ex = rel * spanHalf;
      const wingHAtX = wingYOffset + Math.sin(dihedral) * (absRel * spanHalf);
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
        });
        nac.position.set(ex, wingHAtX - engR * 1.38, leadingZ - engLen * 0.08);
        group.add(nac);
      }
    }
  } else if (spec.engineMount === 'trijet') {
    // Underwing #1 & #3 engines (MD-11 / DC-10)
    for (const rel of [-0.35, 0.35]) {
      const ex = rel * spanHalf;
      const leadingZ = wingRootZ + sweepZ * Math.abs(rel);
      const wingHAtX = wingYOffset + Math.sin(dihedral) * Math.abs(ex);
      const nac = buildTurbofan(engR, engLen, nacelleMat, darkMetalMat, chromeMat, bodyMat, {
        chevrons: false,
        castShadow,
        includePylon: true,
      });
      nac.position.set(ex, wingHAtX - engR * 1.35, leadingZ - engLen * 0.06);
      group.add(nac);
    }
    // Iconic tail-mounted #2 center engine inside vertical stabilizer base!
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
          new THREE.CylinderGeometry(engR * 0.72, engR * 0.85, engLen * 0.6, 12),
          darkMetalMat
        );
        nozzle.rotation.x = Math.PI / 2;
        nozzle.position.set(ox, bodyY, length * 0.46);
        group.add(nozzle);
        const burner = new THREE.Mesh(
          new THREE.CircleGeometry(engR * 0.6, 10),
          new THREE.MeshBasicMaterial({ color: '#F97316' })
        );
        burner.position.set(ox, bodyY, length * 0.46 + engLen * 0.305);
        group.add(burner);
      }
    } else {
      // Rear-fuselage twin turbofans (CRJ-900, Gulfstream G650, CitationJet)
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
    const spinner = new THREE.Mesh(new THREE.ConeGeometry(rad * 0.28, rad * 0.65, 8), darkMetalMat);
    spinner.rotation.x = -Math.PI / 2;
    spinner.position.set(0, bodyY, length * (noseTip - 0.03));
    group.add(spinner);

    const prop = new THREE.Group();
    prop.name = 'prop-rotor';
    prop.position.set(0, bodyY, length * (noseTip - 0.02));
    const blade = new THREE.Mesh(new THREE.BoxGeometry(spanHalf * 0.48, 0.015, 0.018), darkMetalMat);
    prop.add(blade);
    group.add(prop);
  }

  // === 4. TAIL EMPENNAGE (CONVENTIONAL, T-TAIL, OR TWIN-FIN) ===
  const finRootY = bodyY + rad * vScale * 0.45;
  const finH = Math.max(0.18, tailHeight - finRootY + gearH * 0.22);
  const finRootChord = length * 0.16;
  const finShape = new THREE.Shape();
  finShape.moveTo(0, 0);
  finShape.lineTo(finRootChord, 0);
  finShape.lineTo(finRootChord * 1.25, finH);
  finShape.lineTo(finRootChord * 0.66, finH);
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
    const finThick = Math.max(0.02, fuseW * 0.12);
    const fGeo = new THREE.ExtrudeGeometry(finShape, { depth: finThick, bevelEnabled: false });
    fGeo.rotateY(-Math.PI / 2);
    fGeo.translate(finThick * 0.5, 0, 0);
    const fin = new THREE.Mesh(fGeo, tailMat);
    fin.position.set(0, finRootY, length * 0.31);
    fin.castShadow = castShadow;
    group.add(fin);
  }

  // Horizontal stabilizers (top of fin for T-tail, tailcone for conventional)
  const hStabY = spec.tailType === 't-tail' ? finRootY + finH * 0.96 : bodyY + rad * vScale * 0.15;
  const hStabZ = spec.tailType === 't-tail' ? length * 0.41 : length * 0.38;
  const hSpan = spanHalf * (spec.tailType === 't-tail' ? 0.34 : 0.38);
  for (const side of [-1, 1]) {
    const hGeo = buildSweptWing(hSpan, finRootChord * 0.78, finRootChord * 0.28, hSpan * 0.52, Math.max(0.012, wingThickness * 0.6));
    const stab = new THREE.Mesh(hGeo, bodyMat);
    stab.scale.x = side;
    stab.position.set(0, hStabY, hStabZ);
    stab.rotation.z = side * (spec.tailType === 't-tail' ? 0 : 0.05);
    group.add(stab);
  }

  // === 5. REALISTIC MULTI-WHEEL LANDING GEAR ===
  if (showGear) {
    const wheelR = Math.max(0.022, isHeavy ? 0.055 : 0.036);
    group.add(buildLandingGearBogie(0, -length * 0.33, gearH, wheelR * 0.85, 2, darkMetalMat, tireMat));
    const mainWheels: 2 | 4 | 6 =
      spec.upperDeck === 'a380-full' || spec.typeCode.startsWith('B77') || spec.typeCode === 'A35K' ? 6 : isHeavy ? 4 : 2;
    for (const side of [-1, 1]) {
      group.add(
        buildLandingGearBogie(
          side * Math.max(rad * 1.1, spanHalf * 0.17),
          length * 0.03,
          gearH,
          wheelR,
          mainWheels,
          darkMetalMat,
          tireMat
        )
      );
    }
  }

  // Anti-collision rotating beacon on top & belly
  const beacon = new THREE.Mesh(
    new THREE.SphereGeometry(Math.max(0.02, s * 0.42), 6, 6),
    new THREE.MeshBasicMaterial({ color: '#EF4444' })
  );
  beacon.position.set(0, bodyY + rad * vScale * (spec.upperDeck !== 'none' ? 1.48 : 1.04), -length * 0.04);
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
