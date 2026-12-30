import * as THREE from 'three';
import { resolveAircraftSpec } from '../../lib/aircraftSpecs';
import { createDetailedAircraft, type LiverySpec } from './aircraftBuilder';

/** Hub-authentic parked fleets with exact ICAO type codes */
export const HUB_FLEETS: Record<string, LiverySpec[]> = {
  KATL: [
    { name: 'DAL', typeCode: 'A359', fuselage: '#F8FAFC', stripe: '#0B2D6E', tail: '#E01933', belly: '#0B2D6E', engine: '#E2E8F0' },
    { name: 'DAL', typeCode: 'B752', fuselage: '#F8FAFC', stripe: '#0B2D6E', tail: '#0B2D6E', belly: '#0B2D6E', engine: '#E2E8F0' },
    { name: 'DAL', typeCode: 'CRJ9', fuselage: '#F8FAFC', stripe: '#0B2D6E', tail: '#E01933', belly: '#0B2D6E', engine: '#E2E8F0' },
    { name: 'SWA', typeCode: 'B38M', fuselage: '#1D4ED8', stripe: '#FACC15', tail: '#DC2626', belly: '#1D4ED8', engine: '#DC2626' },
  ],
  OMDB: [
    { name: 'UAE', typeCode: 'A388', fuselage: '#FFFFFF', stripe: '#C8A951', tail: '#D71920', belly: '#F1F5F9', engine: '#FFFFFF' },
    { name: 'UAE', typeCode: 'A388', fuselage: '#FFFFFF', stripe: '#C8A951', tail: '#007A3D', belly: '#F1F5F9', engine: '#FFFFFF' },
    { name: 'UAE', typeCode: 'B77W', fuselage: '#FFFFFF', stripe: '#C8A951', tail: '#D71920', belly: '#F1F5F9', engine: '#FFFFFF' },
    { name: 'FDB', typeCode: 'B38M', fuselage: '#FFFFFF', stripe: '#0057A8', tail: '#F26522', belly: '#0057A8', engine: '#FFFFFF' },
  ],
  KDFW: [
    { name: 'AAL', typeCode: 'B789', fuselage: '#D1D5DB', stripe: '#1D4ED8', tail: '#DC2626', belly: '#9CA3AF', engine: '#E5E7EB' },
    { name: 'AAL', typeCode: 'B77W', fuselage: '#D1D5DB', stripe: '#1D4ED8', tail: '#DC2626', belly: '#9CA3AF', engine: '#E5E7EB' },
    { name: 'QTR', typeCode: 'A35K', fuselage: '#F8FAFC', stripe: '#5C0632', tail: '#5C0632', belly: '#CBD5E1', engine: '#5C0632' },
    { name: 'AAL', typeCode: 'A21N', fuselage: '#D1D5DB', stripe: '#1D4ED8', tail: '#1D4ED8', belly: '#9CA3AF', engine: '#E5E7EB' },
  ],
  KDEN: [
    { name: 'UAL', typeCode: 'B789', fuselage: '#FFFFFF', stripe: '#1D4ED8', tail: '#0C2340', belly: '#94A3B8', engine: '#0C2340' },
    { name: 'UAL', typeCode: 'B39M', fuselage: '#FFFFFF', stripe: '#1D4ED8', tail: '#1D4ED8', belly: '#94A3B8', engine: '#0C2340' },
    { name: 'SWA', typeCode: 'B738', fuselage: '#1D4ED8', stripe: '#F59E0B', tail: '#DC2626', belly: '#1D4ED8', engine: '#DC2626' },
    { name: 'FFT', typeCode: 'A21N', fuselage: '#FFFFFF', stripe: '#047857', tail: '#047857', belly: '#F8FAFC', engine: '#047857' },
  ],
  LTFM: [
    { name: 'THY', typeCode: 'B77W', fuselage: '#FFFFFF', stripe: '#C8102E', tail: '#C8102E', belly: '#E2E8F0', engine: '#FFFFFF' },
    { name: 'THY', typeCode: 'A359', fuselage: '#FFFFFF', stripe: '#C8102E', tail: '#C8102E', belly: '#E2E8F0', engine: '#FFFFFF' },
    { name: 'THY', typeCode: 'B789', fuselage: '#FFFFFF', stripe: '#C8102E', tail: '#C8102E', belly: '#E2E8F0', engine: '#FFFFFF' },
    { name: 'PGT', typeCode: 'A21N', fuselage: '#FFFFFF', stripe: '#F59E0B', tail: '#F59E0B', belly: '#E2E8F0', engine: '#F59E0B' },
  ],
  EGLL: [
    { name: 'BAW', typeCode: 'A388', fuselage: '#FFFFFF', stripe: '#075AAA', tail: '#DA291C', belly: '#075AAA', engine: '#FFFFFF' },
    { name: 'BAW', typeCode: 'B744', fuselage: '#FFFFFF', stripe: '#075AAA', tail: '#DA291C', belly: '#075AAA', engine: '#FFFFFF' },
    { name: 'VIR', typeCode: 'A35K', fuselage: '#FFFFFF', stripe: '#E10A0A', tail: '#E10A0A', belly: '#CBD5E1', engine: '#E10A0A' },
    { name: 'BAW', typeCode: 'A20N', fuselage: '#FFFFFF', stripe: '#075AAA', tail: '#075AAA', belly: '#075AAA', engine: '#FFFFFF' },
  ],
  VIDP: [
    { name: 'AIC', typeCode: 'A359', fuselage: '#FFFFFF', stripe: '#9E1B32', tail: '#9E1B32', belly: '#D4AF37', engine: '#9E1B32' },
    { name: 'AIC', typeCode: 'B788', fuselage: '#FFFFFF', stripe: '#9E1B32', tail: '#9E1B32', belly: '#D4AF37', engine: '#9E1B32' },
    { name: 'IGO', typeCode: 'A21N', fuselage: '#FFFFFF', stripe: '#001B94', tail: '#001B94', belly: '#E2E8F0', engine: '#001B94' },
    { name: 'IGO', typeCode: 'AT76', fuselage: '#FFFFFF', stripe: '#001B94', tail: '#001B94', belly: '#E2E8F0', engine: '#001B94' },
  ],
  ZGGG: [
    { name: 'CSN', typeCode: 'A388', fuselage: '#FFFFFF', stripe: '#0072CE', tail: '#DC2626', belly: '#0072CE', engine: '#FFFFFF' },
    { name: 'CSN', typeCode: 'B789', fuselage: '#FFFFFF', stripe: '#0072CE', tail: '#0072CE', belly: '#0072CE', engine: '#FFFFFF' },
    { name: 'CCA', typeCode: 'B748', fuselage: '#FFFFFF', stripe: '#C8102E', tail: '#C8102E', belly: '#CBD5E1', engine: '#FFFFFF' },
    { name: 'CSN', typeCode: 'A21N', fuselage: '#FFFFFF', stripe: '#0072CE', tail: '#0072CE', belly: '#0072CE', engine: '#FFFFFF' },
  ],
  RJTT: [
    { name: 'ANA', typeCode: 'B789', fuselage: '#FFFFFF', stripe: '#00467F', tail: '#00467F', belly: '#CBD5E1', engine: '#00467F' },
    { name: 'JAL', typeCode: 'A35K', fuselage: '#FFFFFF', stripe: '#CC0000', tail: '#CC0000', belly: '#F8FAFC', engine: '#FFFFFF' },
    { name: 'ANA', typeCode: 'B77W', fuselage: '#FFFFFF', stripe: '#00A0DF', tail: '#00467F', belly: '#CBD5E1', engine: '#00467F' },
    { name: 'JAL', typeCode: 'B738', fuselage: '#FFFFFF', stripe: '#CC0000', tail: '#CC0000', belly: '#F8FAFC', engine: '#FFFFFF' },
  ],
  KLAX: [
    { name: 'QFA', typeCode: 'A388', fuselage: '#FFFFFF', stripe: '#E40000', tail: '#E40000', belly: '#CBD5E1', engine: '#FFFFFF' },
    { name: 'DAL', typeCode: 'A359', fuselage: '#F8FAFC', stripe: '#0B2D6E', tail: '#E01933', belly: '#0B2D6E', engine: '#E2E8F0' },
    { name: 'UAL', typeCode: 'B789', fuselage: '#FFFFFF', stripe: '#1D4ED8', tail: '#0C2340', belly: '#94A3B8', engine: '#0C2340' },
    { name: 'AAL', typeCode: 'B77W', fuselage: '#D1D5DB', stripe: '#1D4ED8', tail: '#DC2626', belly: '#9CA3AF', engine: '#E5E7EB' },
  ],
};

function makeTerminalLabel(text: string, x: number, y: number, z: number): THREE.Sprite {
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 64;
  const ctx = canvas.getContext('2d')!;
  ctx.fillStyle = 'rgba(31, 36, 43, 0.88)';
  ctx.beginPath();
  ctx.roundRect(14, 10, 228, 44, 22);
  ctx.fill();
  ctx.strokeStyle = 'rgba(229, 231, 235, 0.72)';
  ctx.lineWidth = 3;
  ctx.stroke();
  ctx.fillStyle = '#FFFFFF';
  ctx.font = '800 28px system-ui, -apple-system, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text, 128, 33, 210);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthTest: false }));
  sprite.position.set(x, y, z);
  sprite.scale.set(3.6, 0.9, 1);
  sprite.renderOrder = 6;
  return sprite;
}

function addServiceVehicle(group: THREE.Object3D, x: number, z: number, color: string, rotY: number, length = 0.55) {
  const g = new THREE.Group();
  const body = new THREE.Mesh(
    new THREE.BoxGeometry(0.24, 0.19, length),
    new THREE.MeshStandardMaterial({ color, roughness: 0.45, metalness: 0.25 }),
  );
  body.position.y = 0.11;
  g.add(body);
  const cab = new THREE.Mesh(
    new THREE.BoxGeometry(0.2, 0.14, length * 0.38),
    new THREE.MeshStandardMaterial({ color: '#111827', roughness: 0.2, metalness: 0.6 }),
  );
  cab.position.set(0, 0.24, -length * 0.2);
  g.add(cab);
  g.position.set(x, 0.02, z);
  g.rotation.y = rotY;
  group.add(g);
}

/** Places a parked hub aircraft + glass jet bridge + support tug safely inside the terminal apron */
function placeGateAircraft(
  group: THREE.Object3D,
  x: number,
  z: number,
  headingRad: number,
  livery: LiverySpec,
  bridgeFrom: [number, number],
  isSoftwareGl: boolean,
) {
  const spec = resolveAircraftSpec(livery.typeCode, livery.typeCode === 'A388' ? 'a380' : 'wideTwin');
  const plane = createDetailedAircraft(spec, livery.fuselage, false, {
    livery,
    showGear: true,
    castShadow: !isSoftwareGl,
    unitScale: 1.05,
  });
  plane.position.set(x, 0.03, z);
  plane.rotation.y = headingRad;
  plane.userData.parkedSpec = {
    icao: `PARKED-${livery.name}-${livery.typeCode}-${Math.round(x * 10)}`,
    name: `${livery.name} ${spec.label}`,
    spec,
  };
  group.add(plane);

  const dx = x - bridgeFrom[0];
  const dz = z - bridgeFrom[1];
  const dist = Math.max(0.55, Math.hypot(dx, dz) - spec.lengthM * 0.015);
  const midX = bridgeFrom[0] + dx * 0.48;
  const midZ = bridgeFrom[1] + dz * 0.48;
  const bridge = new THREE.Mesh(
    new THREE.BoxGeometry(0.28, 0.34, dist),
    new THREE.MeshStandardMaterial({ color: '#CBD5E1', roughness: 0.42, metalness: 0.3 }),
  );
  bridge.position.set(midX, spec.upperDeck === 'a380-full' ? 1.0 : 0.78, midZ);
  bridge.rotation.y = Math.atan2(dx, dz);
  group.add(bridge);

  const leg = new THREE.Mesh(
    new THREE.CylinderGeometry(0.05, 0.05, 0.72, 6),
    new THREE.MeshStandardMaterial({ color: '#475569' }),
  );
  leg.position.set(midX, 0.36, midZ);
  group.add(leg);

  addServiceVehicle(group, x + 0.85, z + 0.35, '#FACC15', headingRad + 0.2, 0.44);
}

export interface TerminalComplexMeta {
  towerPos: [number, number];
  towerStyle: 'standard' | 'tulip' | 'tall' | 'minaret';
  apron: { w: number; d: number; x: number; z: number; rotY?: number };
  hangarPos: [number, number];
  tankPos: [number, number];
}

/**
 * Builds architecturally faithful, collision-free terminals (ALL major terminals at each hub)
 * strictly inside the clear runway corridor verified in topAirports3d.ts.
 */
export function buildStructuredTerminalComplex(
  group: THREE.Group,
  icao: string,
  mats: {
    terminalMat: THREE.Material;
    glassMat: THREE.Material;
    roofMat: THREE.Material;
    silverRoofMat: THREE.Material;
    darkMat: THREE.Material;
  },
  isSoftwareGl: boolean,
): TerminalComplexMeta {
  const fleet = HUB_FLEETS[icao] ?? HUB_FLEETS.EGLL;
  const buildIn = (parent: THREE.Object3D) => ({
    box: (
      w: number,
      h: number,
      d: number,
      x: number,
      y: number,
      z: number,
      mat: THREE.Material,
      rotY = 0,
    ) => {
      const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
      m.position.set(x, y, z);
      m.rotation.y = rotY;
      m.castShadow = !isSoftwareGl;
      m.receiveShadow = true;
      parent.add(m);
      return m;
    },
    pier: (w: number, d: number, x: number, z: number, rotY = 0, h = 1.85) => {
      const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mats.terminalMat);
      m.position.set(x, h / 2, z);
      m.rotation.y = rotY;
      m.castShadow = !isSoftwareGl;
      m.receiveShadow = true;
      parent.add(m);
      const g = new THREE.Mesh(new THREE.BoxGeometry(w + 0.12, h * 0.52, d - 0.15), mats.glassMat);
      g.position.set(x, h * 0.58, z);
      g.rotation.y = rotY;
      parent.add(g);
      const r = new THREE.Mesh(new THREE.BoxGeometry(w + 0.25, 0.2, d + 0.2), mats.roofMat);
      r.position.set(x, h + 0.1, z);
      r.rotation.y = rotY;
      parent.add(r);
    },
  });

  // 1. KATL — Atlanta: Domestic West + Concourses T, A, B, C, D, E, F along central E-W Plane Train spine
  // Clear runway corridor: z in [-9.5, +9.5], x in [-13.5, +13.5]
  if (icao === 'KATL') {
    const b = buildIn(group);
    // Central underground Plane Train spine + Domestic/Int'l headhouses
    b.box(23.0, 0.9, 1.8, 0, 0.45, 0, mats.darkMat);
    b.pier(2.6, 8.6, -10.6, 0, 0, 2.3); // Domestic Terminal + T
    group.add(makeTerminalLabel('DOM · T', -10.6, 3.6, 0));
    const xs = [-6.8, -3.2, 0.4, 4.0, 7.6];
    const names = ['A', 'B', 'C', 'D', 'E'];
    xs.forEach((px, idx) => {
      b.pier(1.6, 11.4, px, 0, 0, 1.9);
      group.add(makeTerminalLabel(names[idx], px, 3.0, 0));
    });
    b.pier(2.8, 8.2, 11.2, 0, 0, 2.35); // International Terminal F
    group.add(makeTerminalLabel('INTL · F', 11.2, 3.6, 0));
    placeGateAircraft(group, -5.0, -4.6, -Math.PI / 2, fleet[0], [-6.0, -4.6], isSoftwareGl);
    placeGateAircraft(group, 2.2, 4.6, Math.PI / 2, fleet[1], [1.2, 4.6], isSoftwareGl);
    placeGateAircraft(group, 5.8, -4.6, -Math.PI / 2, fleet[2], [4.8, -4.6], isSoftwareGl);
    placeGateAircraft(group, 9.4, 4.4, Math.PI / 2, fleet[3], [8.4, 4.4], isSoftwareGl);
    return {
      towerPos: [-12.6, 7.6],
      towerStyle: 'tall',
      apron: { w: 26, d: 17.5, x: 0, z: 0 },
      hangarPos: [-19.5, -2.5],
      tankPos: [19.5, 4.0],
    };
  }

  // 2. OMDB — Dubai: Oriented parallel to 12/30 runways (29 deg)! T1, T3 (Concourses A, B, C) + T2 North
  if (icao === 'OMDB') {
    const rotGroup = new THREE.Group();
    rotGroup.rotation.y = THREE.MathUtils.degToRad(-29); // align with 119 deg NW-SE runways
    group.add(rotGroup);
    const b = buildIn(rotGroup);

    // Concourse A (A380), Concourse B (attached to T3), Concourse C/T1
    for (const [cx, cz, len, lbl] of [
      [-6.0, -1.6, 8.2, 'CONC A'],
      [0.4, 0.8, 9.0, 'T3 · B'],
      [6.4, -0.8, 7.2, 'T1 · C'],
    ] as const) {
      b.box(len, 2.3, 2.5, cx, 1.15, cz, mats.terminalMat);
      b.box(len - 0.3, 1.25, 2.65, cx, 1.3, cz, mats.glassMat);
      const wingRoof = new THREE.Mesh(
        new THREE.CylinderGeometry(1.55, 1.55, len + 0.6, 18, 1, false, 0, Math.PI),
        mats.silverRoofMat,
      );
      wingRoof.rotation.z = Math.PI / 2;
      wingRoof.scale.set(1, 0.42, 1.0);
      wingRoof.position.set(cx, 2.3, cz);
      rotGroup.add(wingRoof);
      rotGroup.add(makeTerminalLabel(lbl, cx, 4.0, cz));
    }
    // Connector Spine
    b.box(15.0, 1.2, 1.4, 0.4, 0.6, -0.2, mats.glassMat);
    // Terminal 2 (separate block on north edge)
    b.pier(5.8, 1.9, -2.5, -4.6, 0, 1.55);
    rotGroup.add(makeTerminalLabel('T2', -2.5, 2.8, -4.6));

    placeGateAircraft(rotGroup, -6.2, 2.1, Math.PI, fleet[0], [-6.2, -0.3], isSoftwareGl);
    placeGateAircraft(rotGroup, -1.2, -3.2, 0, fleet[1], [-1.2, -0.6], isSoftwareGl);
    placeGateAircraft(rotGroup, 2.8, 3.8, Math.PI, fleet[2], [2.8, 2.0], isSoftwareGl);
    placeGateAircraft(rotGroup, 6.8, -3.8, 0, fleet[3], [6.8, -2.0], isSoftwareGl);

    return {
      towerPos: [10.8, 4.2],
      towerStyle: 'minaret',
      apron: { w: 20.5, d: 10.6, x: 0, z: 0, rotY: THREE.MathUtils.degToRad(-29) },
      hangarPos: [15.5, 4.5],
      tankPos: [-15.5, -3.5],
    };
  }

  // 3. KDFW — Dallas-Fort Worth: ALL 5 semi-circular horseshoe Terminals (A, B, C, D, E) flanking Int'l Parkway!
  // Clear central corridor: x in [-10, +10], z in [-11.5, +11.5]
  if (icao === 'KDFW') {
    const road = new THREE.Mesh(
      new THREE.PlaneGeometry(2.0, 22.5),
      new THREE.MeshStandardMaterial({ color: '#1F242B', roughness: 0.9 }),
    );
    road.rotation.x = -Math.PI / 2;
    road.position.set(0, 0.03, 0);
    group.add(road);

    const horseshoes: Array<{ x: number; z: number; side: -1 | 1; label: string }> = [
      { x: -4.2, z: -7.2, side: -1, label: 'TERM B' },
      { x: -4.2, z: 0.0, side: -1, label: 'TERM D' },
      { x: 4.2, z: -7.2, side: 1, label: 'TERM A' },
      { x: 4.2, z: 0.0, side: 1, label: 'TERM C' },
      { x: 4.2, z: 7.2, side: 1, label: 'TERM E' },
    ];
    for (const hs of horseshoes) {
      const arc = new THREE.Mesh(new THREE.TorusGeometry(2.85, 0.72, 8, 20, Math.PI * 1.05), mats.terminalMat);
      arc.rotation.x = Math.PI / 2;
      arc.rotation.z = hs.side === -1 ? Math.PI * 0.48 : -Math.PI * 0.52;
      arc.scale.set(1, 1, 1.35);
      arc.position.set(hs.x, 0.95, hs.z);
      arc.castShadow = !isSoftwareGl;
      group.add(arc);
      const roof = new THREE.Mesh(new THREE.TorusGeometry(2.85, 0.76, 6, 20, Math.PI * 1.05), mats.roofMat);
      roof.rotation.x = Math.PI / 2;
      roof.rotation.z = arc.rotation.z;
      roof.scale.set(1, 1, 0.25);
      roof.position.set(hs.x, 1.9, hs.z);
      group.add(roof);
      group.add(makeTerminalLabel(hs.label, hs.x + hs.side * 0.8, 3.0, hs.z));
    }
    placeGateAircraft(group, -8.5, -7.2, Math.PI * 0.5, fleet[0], [-7.0, -7.2], isSoftwareGl);
    placeGateAircraft(group, -8.5, 0.0, Math.PI * 0.5, fleet[1], [-7.0, 0.0], isSoftwareGl);
    placeGateAircraft(group, 8.5, -7.2, -Math.PI * 0.5, fleet[2], [7.0, -7.2], isSoftwareGl);
    placeGateAircraft(group, 8.5, 7.2, -Math.PI * 0.5, fleet[3], [7.0, 7.2], isSoftwareGl);
    return {
      towerPos: [-2.0, 8.2],
      towerStyle: 'tall',
      apron: { w: 20.5, d: 23.0, x: 0, z: 0 },
      hangarPos: [-8.0, 9.2],
      tankPos: [-11.2, -13.0],
    };
  }

  // 4. KDEN — Denver: Jeppesen white tent terminal dead South + parallel E-W Concourses A, B, C North
  // Clear central corridor: x in [-10.5, +10.5], z in [-10.5, +12.0]
  if (icao === 'KDEN') {
    const b = buildIn(group);
    // Jeppesen Main Terminal (South)
    b.box(15.5, 2.5, 3.6, 0, 1.25, 8.6, mats.terminalMat);
    b.box(15.0, 1.4, 3.75, 0, 1.35, 8.6, mats.glassMat);
    const tentMat = new THREE.MeshStandardMaterial({ color: '#F8FAFC', roughness: 0.42 });
    for (let i = -3; i <= 3; i++) {
      const peak = new THREE.Mesh(new THREE.ConeGeometry(1.9, 2.3, 4), tentMat);
      peak.rotation.y = Math.PI / 4;
      peak.position.set(i * 2.15, 3.6, 8.6);
      peak.castShadow = !isSoftwareGl;
      group.add(peak);
    }
    group.add(makeTerminalLabel('JEPPESEN', 0, 5.4, 8.6));
    // Underground Train Connector Spine
    b.box(1.8, 0.9, 17.0, 0, 0.45, 0.2, mats.darkMat);
    // Concourses A, B, C
    for (const [cz, len, lbl] of [
      [3.0, 15.6, 'CONC A'],
      [-2.4, 18.2, 'CONC B'],
      [-7.8, 13.8, 'CONC C'],
    ] as const) {
      b.pier(len, 1.8, 0, cz, 0, 1.85);
      group.add(makeTerminalLabel(lbl, 0, 3.1, cz));
    }
    placeGateAircraft(group, -5.8, -5.2, Math.PI, fleet[0], [-5.8, -3.3], isSoftwareGl);
    placeGateAircraft(group, 5.8, -5.2, Math.PI, fleet[1], [5.8, -3.3], isSoftwareGl);
    placeGateAircraft(group, -5.2, 0.3, Math.PI, fleet[2], [-5.2, 2.1], isSoftwareGl);
    placeGateAircraft(group, 5.2, 0.3, Math.PI, fleet[3], [5.2, 2.1], isSoftwareGl);
    return {
      towerPos: [9.4, 5.8],
      towerStyle: 'tall',
      apron: { w: 20.8, d: 21.8, x: 0, z: 0.6 },
      hangarPos: [-8.5, 14.5],
      tankPos: [8.5, -13.5],
    };
  }

  // 5. LTFM — Istanbul: Single massive winged roof mega-terminal + 5 radial piers (A, B, D, F, G)
  // Clear central corridor: x in [-12, +12], z in [-7, +9]
  if (icao === 'LTFM') {
    const b = buildIn(group);
    b.box(19.0, 2.6, 4.4, 0, 1.3, 5.6, mats.terminalMat);
    b.box(18.4, 1.5, 4.55, 0, 1.4, 5.6, mats.glassMat);
    b.box(20.0, 0.42, 5.1, 0, 2.8, 5.6, mats.silverRoofMat);
    group.add(makeTerminalLabel('IST MAIN TERM', 0, 4.4, 5.6));

    const piers: Array<[number, number, number, number, string]> = [
      [-8.4, 0.6, 0.34, 7.2, 'PIER A'],
      [-4.2, 0.8, 0.14, 7.0, 'PIER B'],
      [0.0, 0.2, 0.0, 7.6, 'PIER D'],
      [4.2, 0.8, -0.14, 7.0, 'PIER F'],
      [8.4, 0.6, -0.34, 7.2, 'PIER G'],
    ];
    for (const [px, pz, rot, len, lbl] of piers) {
      b.pier(1.55, len, px, pz, rot, 1.9);
      group.add(makeTerminalLabel(lbl, px, 2.9, pz));
    }
    placeGateAircraft(group, -6.8, -4.6, Math.PI, fleet[0], [-5.2, -2.5], isSoftwareGl);
    placeGateAircraft(group, -2.0, -4.8, Math.PI, fleet[1], [-0.4, -3.4], isSoftwareGl);
    placeGateAircraft(group, 2.4, -4.8, Math.PI, fleet[2], [0.8, -3.4], isSoftwareGl);
    placeGateAircraft(group, 7.0, -4.6, Math.PI, fleet[3], [5.2, -2.5], isSoftwareGl);
    return {
      towerPos: [10.6, 7.4],
      towerStyle: 'tulip',
      apron: { w: 23.0, d: 16.0, x: 0, z: 0.8 },
      hangarPos: [-8.5, 13.5],
      tankPos: [8.0, -13.0],
    };
  }

  // 6. EGLL — London Heathrow: ALL terminals! T5 + T5B + T5C (West), T2 + T3 (Central Area), T4 (South perimeter!)
  // Runways at z = -12.5 (09L/27R) and z = +12.5 (09R/27L).
  if (icao === 'EGLL') {
    const b = buildIn(group);
    // Terminal 5 (far West inside runway pair)
    b.box(3.0, 2.7, 7.4, -11.0, 1.35, 0, mats.terminalMat);
    b.box(3.15, 1.7, 7.0, -11.0, 1.45, 0, mats.glassMat);
    const t5Arch = new THREE.Mesh(new THREE.CylinderGeometry(2.0, 2.0, 7.8, 18, 1, false, 0, Math.PI), mats.roofMat);
    t5Arch.rotation.x = Math.PI / 2;
    t5Arch.scale.set(1, 0.35, 1);
    t5Arch.position.set(-11.0, 2.7, 0);
    group.add(t5Arch);
    group.add(makeTerminalLabel('T5A', -11.0, 4.1, 0));

    // Satellites T5B & T5C
    b.pier(1.4, 6.2, -7.2, 0, 0, 1.85);
    group.add(makeTerminalLabel('T5B', -7.2, 3.0, 0));
    b.pier(1.4, 6.2, -4.0, 0, 0, 1.85);
    group.add(makeTerminalLabel('T5C', -4.0, 3.0, 0));

    // Central Terminal Area: Terminal 2 (Queen's Terminal) & Terminal 3
    b.pier(6.2, 2.8, 3.2, -2.6, 0, 2.15);
    group.add(makeTerminalLabel('T2', 3.2, 3.4, -2.6));
    b.pier(5.8, 2.6, 3.6, 2.6, 0, 2.0);
    group.add(makeTerminalLabel('T3', 3.6, 3.3, 2.6));
    b.box(2.0, 1.0, 2.6, 3.2, 0.5, 0, mats.darkMat);

    // Terminal 4 (South perimeter — strictly south of Runway 09R/27L at z = +12.5!)
    const t4Apron = new THREE.Mesh(
      new THREE.PlaneGeometry(11.5, 6.0),
      new THREE.MeshStandardMaterial({ color: '#4B525C', roughness: 0.9 }),
    );
    t4Apron.rotation.x = -Math.PI / 2;
    t4Apron.position.set(4.5, 0.015, 17.5);
    group.add(t4Apron);
    b.pier(7.2, 2.4, 4.5, 17.8, 0, 2.0);
    group.add(makeTerminalLabel('T4', 4.5, 3.3, 17.8));

    placeGateAircraft(group, -9.2, -4.2, Math.PI, fleet[0], [-9.2, -2.0], isSoftwareGl);
    placeGateAircraft(group, -5.6, -4.6, Math.PI, fleet[1], [-5.6, -2.8], isSoftwareGl);
    placeGateAircraft(group, 1.6, -5.4, Math.PI, fleet[2], [1.6, -3.9], isSoftwareGl);
    placeGateAircraft(group, 5.2, 5.6, 0, fleet[3], [5.2, 3.9], isSoftwareGl);

    return {
      towerPos: [0.4, 0.2],
      towerStyle: 'tall',
      apron: { w: 22.8, d: 15.2, x: -2.0, z: 0 },
      hangarPos: [-8.5, 18.0],
      tankPos: [14.0, -2.0],
    };
  }

  // 7. VIDP — New Delhi (IGIA): T3 sweeping headhouse + angled piers, T2 north, T1 NE (north of 09/27)
  // Runways: 09/27 (z=-12.5), 10/28 (z=-19), 11L/29R (z=+13), 11R/29L (z=+18)
  if (icao === 'VIDP') {
    const b = buildIn(group);
    // T3 Integrated Terminal
    b.box(13.5, 2.5, 3.6, -3.0, 1.25, 3.2, mats.terminalMat);
    b.box(13.0, 1.4, 3.75, -3.0, 1.35, 3.2, mats.glassMat);
    b.box(14.2, 0.35, 4.1, -3.0, 2.65, 3.2, mats.silverRoofMat);
    group.add(makeTerminalLabel('T3 INTL', -3.0, 4.0, 3.2));
    // T3 radial finger piers (Int'l & Domestic piers)
    for (const [px, pz, rot, lbl] of [
      [-7.2, -1.6, 0.22, 'PIER A'],
      [-3.0, -2.0, 0, 'PIER B'],
      [1.2, -1.6, -0.22, 'PIER C'],
    ] as const) {
      b.pier(1.6, 6.4, px, pz, rot, 1.85);
      group.add(makeTerminalLabel(lbl, px, 2.9, pz));
    }
    // Terminal 2 (just East of T3)
    b.pier(5.0, 2.6, 5.8, -0.4, 0, 1.9);
    group.add(makeTerminalLabel('T2', 5.8, 3.2, -0.4));
    // Terminal 1 (Northeast — safely north-east of 09/27? place east inside clear NE pocket!)
    b.pier(5.2, 2.4, 7.6, -5.2, 0, 1.8);
    group.add(makeTerminalLabel('T1 DOM', 7.6, 3.0, -5.2));

    placeGateAircraft(group, -8.8, -5.4, Math.PI, fleet[0], [-7.8, -3.6], isSoftwareGl);
    placeGateAircraft(group, -3.0, -5.6, Math.PI, fleet[1], [-3.0, -4.4], isSoftwareGl);
    placeGateAircraft(group, 1.8, -5.4, Math.PI, fleet[2], [1.4, -3.6], isSoftwareGl);
    placeGateAircraft(group, 6.2, 3.6, 0, fleet[3], [5.8, 0.9], isSoftwareGl);

    return {
      towerPos: [-10.0, 0.5],
      towerStyle: 'tall',
      apron: { w: 22.0, d: 14.2, x: -0.5, z: -0.5 },
      hangarPos: [-15.5, 4.5],
      tankPos: [14.5, 3.5],
    };
  }

  // 8. ZGGG — Guangzhou Baiyun: T1 (South dragonfly) & T2 (North) connected by spine, flanked by N-S runways!
  if (icao === 'ZGGG') {
    const b = buildIn(group);
    // Terminal 1 (South)
    b.box(13.0, 2.4, 3.0, 0, 1.2, 5.0, mats.terminalMat);
    b.box(12.4, 1.35, 3.15, 0, 1.3, 5.0, mats.glassMat);
    b.box(13.6, 0.32, 3.5, 0, 2.55, 5.0, mats.silverRoofMat);
    group.add(makeTerminalLabel('T1', 0, 3.8, 5.0));
    for (const side of [-1, 1]) {
      b.pier(6.2, 1.5, side * 5.0, 2.2, side * -0.25, 1.75);
    }
    // Terminal 2 (North)
    b.box(13.0, 2.5, 3.2, 0, 1.25, -5.2, mats.terminalMat);
    b.box(12.4, 1.4, 3.35, 0, 1.35, -5.2, mats.glassMat);
    b.box(13.6, 0.35, 3.7, 0, 2.65, -5.2, mats.silverRoofMat);
    group.add(makeTerminalLabel('T2', 0, 3.9, -5.2));
    for (const side of [-1, 1]) {
      b.pier(6.2, 1.5, side * 5.0, -2.4, side * 0.25, 1.75);
    }
    // Central spine connector
    b.box(2.0, 1.0, 7.6, 0, 0.5, 0, mats.glassMat);

    placeGateAircraft(group, -6.5, -0.4, Math.PI, fleet[0], [-6.5, -2.1], isSoftwareGl);
    placeGateAircraft(group, -2.8, 0.2, 0, fleet[1], [-2.8, 1.8], isSoftwareGl);
    placeGateAircraft(group, 2.8, 0.2, 0, fleet[2], [2.8, 1.8], isSoftwareGl);
    placeGateAircraft(group, 6.5, -0.4, Math.PI, fleet[3], [6.5, -2.1], isSoftwareGl);

    return {
      towerPos: [-10.0, 0.0],
      towerStyle: 'standard',
      apron: { w: 20.5, d: 18.8, x: 0, z: 0 },
      hangarPos: [-8.5, 13.0],
      tankPos: [8.5, -13.0],
    };
  }

  // 9. RJTT — Tokyo Haneda: Reclaimed island waterfront with T1, T2 & T3 International!
  if (icao === 'RJTT') {
    const b = buildIn(group);
    // Seawall along east bay edge
    const seawall = new THREE.Mesh(
      new THREE.BoxGeometry(66, 0.6, 1.2),
      new THREE.MeshStandardMaterial({ color: '#475569', roughness: 0.88 }),
    );
    seawall.position.set(6, 0.2, -26);
    group.add(seawall);

    // T1 (West Domestic) & T2 (East Domestic facing Tokyo Bay)
    b.pier(2.6, 10.6, -2.8, -0.2, 0.14, 2.15);
    group.add(makeTerminalLabel('T1', -2.8, 3.5, -0.2));
    b.pier(2.6, 10.6, 3.8, -0.6, 0.14, 2.15);
    group.add(makeTerminalLabel('T2', 3.8, 3.5, -0.6));
    // T3 International (West/South-West)
    b.pier(6.4, 2.4, -5.8, 6.0, -0.1, 2.25);
    group.add(makeTerminalLabel('T3 INTL', -5.8, 3.6, 6.0));

    placeGateAircraft(group, -6.4, -1.6, -Math.PI / 2, fleet[0], [-4.2, -1.6], isSoftwareGl);
    placeGateAircraft(group, 0.4, -3.2, -Math.PI / 2, fleet[1], [2.4, -3.2], isSoftwareGl);
    placeGateAircraft(group, 7.2, 1.0, Math.PI / 2, fleet[2], [5.1, 1.0], isSoftwareGl);
    placeGateAircraft(group, -6.0, 3.2, 0, fleet[3], [-5.8, 4.8], isSoftwareGl);

    return {
      towerPos: [0.6, 4.8],
      towerStyle: 'tall',
      apron: { w: 18.8, d: 15.8, x: -0.4, z: 0.6 },
      hangarPos: [-8.2, -9.8],
      tankPos: [8.0, 10.2],
    };
  }

  // 10. KLAX — Los Angeles: Iconic U-shaped CTA (Terminals 1–8 + Tom Bradley Int'l West) + parabolic Theme Building!
  // Clear central corridor: x in [-11.5, +11.5], z in [-6.5, +6.5]
  const b = buildIn(group);
  const horseshoe = new THREE.Mesh(
    new THREE.TorusGeometry(6.8, 0.72, 6, 36, Math.PI),
    new THREE.MeshStandardMaterial({ color: '#1F242B', roughness: 0.9 }),
  );
  horseshoe.rotation.x = Math.PI / 2;
  horseshoe.rotation.z = -Math.PI / 2;
  horseshoe.position.set(2.5, 0.04, 0);
  group.add(horseshoe);

  // Tom Bradley International Terminal (West end)
  b.pier(2.6, 9.6, -7.8, 0, 0, 2.45);
  group.add(makeTerminalLabel('TBIT', -7.8, 3.9, 0));

  // North Terminals 1, 2, 3
  for (const [tx, lbl] of [
    [-2.5, 'T3'],
    [1.8, 'T2'],
    [6.1, 'T1'],
  ] as const) {
    b.pier(3.4, 2.1, tx, -4.6, 0, 1.9);
    group.add(makeTerminalLabel(lbl, tx, 3.0, -4.6));
  }
  // South Terminals 4, 5, 6, 7/8
  for (const [tx, lbl] of [
    [-3.2, 'T4'],
    [0.8, 'T5'],
    [4.6, 'T6'],
    [8.2, 'T7/8'],
  ] as const) {
    b.pier(2.9, 2.1, tx, 4.6, 0, 1.9);
    group.add(makeTerminalLabel(lbl, tx, 3.0, 4.6));
  }

  // Iconic Theme Building parabolic arches in center of horseshoe
  const theme = new THREE.Group();
  theme.position.set(0.8, 0, 0);
  const saucer = new THREE.Mesh(
    new THREE.SphereGeometry(1.4, 18, 10),
    new THREE.MeshStandardMaterial({ color: '#F3F4F6', roughness: 0.3 }),
  );
  saucer.scale.set(1.25, 0.32, 1.25);
  saucer.position.y = 2.0;
  theme.add(saucer);
  for (let a = 0; a < 2; a++) {
    const arch = new THREE.Mesh(
      new THREE.TorusGeometry(2.75, 0.18, 8, 28, Math.PI),
      new THREE.MeshStandardMaterial({ color: '#E5E7EB', roughness: 0.28 }),
    );
    arch.rotation.y = (a * Math.PI) / 2;
    theme.add(arch);
  }
  group.add(theme);

  placeGateAircraft(group, -10.8, -2.4, -Math.PI / 2, fleet[0], [-9.1, -2.4], isSoftwareGl);
  placeGateAircraft(group, -10.8, 2.4, -Math.PI / 2, fleet[1], [-9.1, 2.4], isSoftwareGl);
  placeGateAircraft(group, -0.4, -7.2, Math.PI, fleet[2], [-0.4, -5.6], isSoftwareGl);
  placeGateAircraft(group, 4.6, 7.2, 0, fleet[3], [4.6, 5.6], isSoftwareGl);

  return {
    towerPos: [4.2, 0.2],
    towerStyle: 'tall',
    apron: { w: 23.6, d: 16.4, x: -0.2, z: 0 },
    hangarPos: [-16.5, 0.0],
    tankPos: [16.5, 0.0],
  };
}
