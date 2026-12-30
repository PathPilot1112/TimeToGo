import * as THREE from 'three';
import { resolveAircraftSpec } from '../../lib/aircraftSpecs';
import { createDetailedAircraft, type LiverySpec } from './aircraftBuilder';

/** Hub-authentic parked fleets with exact ICAO type codes (lengths, spans, engines match reality) */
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

function addServiceVehicle(group: THREE.Group, x: number, z: number, color: string, rotY: number, length = 0.65) {
  const g = new THREE.Group();
  const body = new THREE.Mesh(
    new THREE.BoxGeometry(0.28, 0.22, length),
    new THREE.MeshStandardMaterial({ color, roughness: 0.45, metalness: 0.25 })
  );
  body.position.y = 0.14;
  g.add(body);
  const cab = new THREE.Mesh(
    new THREE.BoxGeometry(0.24, 0.16, length * 0.38),
    new THREE.MeshStandardMaterial({ color: '#0F172A', roughness: 0.2, metalness: 0.6 })
  );
  cab.position.set(0, 0.28, -length * 0.2);
  g.add(cab);
  g.position.set(x, 0.02, z);
  g.rotation.y = rotY;
  group.add(g);
}

/** Places a parked hub aircraft + passenger jet bridge + support tug at exact stand coordinates */
function placeGateAircraft(
  group: THREE.Group,
  x: number,
  z: number,
  headingRad: number,
  livery: LiverySpec,
  bridgeFrom: [number, number],
  isSoftwareGl: boolean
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

  // Glass jet bridge connecting pier wall to aircraft forward door
  const dx = x - bridgeFrom[0];
  const dz = z - bridgeFrom[1];
  const dist = Math.max(0.8, Math.hypot(dx, dz) - spec.lengthM * 0.018);
  const midX = bridgeFrom[0] + dx * 0.45;
  const midZ = bridgeFrom[1] + dz * 0.45;
  const bridge = new THREE.Mesh(
    new THREE.BoxGeometry(0.36, 0.42, dist),
    new THREE.MeshStandardMaterial({ color: '#CBD5E1', roughness: 0.4, metalness: 0.35 })
  );
  bridge.position.set(midX, spec.upperDeck === 'a380-full' ? 1.25 : 0.92, midZ);
  bridge.rotation.y = Math.atan2(dx, dz);
  group.add(bridge);

  const leg = new THREE.Mesh(
    new THREE.CylinderGeometry(0.06, 0.06, 0.9, 6),
    new THREE.MeshStandardMaterial({ color: '#475569' })
  );
  leg.position.set(midX, 0.45, midZ);
  group.add(leg);

  // Ground tug + fuel truck
  addServiceVehicle(group, x + 1.15, z + 0.55, '#FACC15', headingRad + 0.25, 0.52);
  addServiceVehicle(group, x - 1.35, z - 0.3, '#F8FAFC', headingRad - 0.2, 0.8);
}

/**
 * Builds distinct, architecturally structured terminal & concourse geometry for each Top 10 airport.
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
  isSoftwareGl: boolean
): { towerPos: [number, number]; towerStyle: 'standard' | 'tulip' | 'tall' | 'minaret' } {
  const fleet = HUB_FLEETS[icao] ?? HUB_FLEETS.EGLL;
  const addBox = (
    w: number,
    h: number,
    d: number,
    x: number,
    y: number,
    z: number,
    mat: THREE.Material,
    rotY = 0
  ) => {
    const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
    m.position.set(x, y, z);
    m.rotation.y = rotY;
    m.castShadow = !isSoftwareGl;
    m.receiveShadow = true;
    group.add(m);
    return m;
  };

  if (icao === 'KATL') {
    // Atlanta: 5 parallel midfield concourses (A–E) connected by central Plane Train spine
    addBox(3.4, 2.2, 24, 0, 1.1, 4, mats.terminalMat);
    for (let i = 0; i < 4; i++) {
      const z = -4.5 + i * 5.8;
      addBox(16, 2.1, 2.1, 0, 1.05, z, mats.terminalMat);
      addBox(15.5, 1.1, 2.25, 0, 1.25, z, mats.glassMat);
      addBox(16.6, 0.28, 2.4, 0, 2.22, z, mats.roofMat);
    }
    placeGateAircraft(group, -5.8, -8.3, 0, fleet[0], [-5.8, -5.5], isSoftwareGl);
    placeGateAircraft(group, 5.8, -8.3, 0, fleet[1], [5.8, -5.5], isSoftwareGl);
    placeGateAircraft(group, -5.8, -2.5, Math.PI, fleet[2], [-5.8, -3.5], isSoftwareGl);
    placeGateAircraft(group, 5.8, -2.5, Math.PI, fleet[3], [5.8, -3.5], isSoftwareGl);
    return { towerPos: [14.5, 10.5], towerStyle: 'tall' };
  }

  if (icao === 'OMDB') {
    // Dubai: Long sweeping curved silver-wing Terminal 3 + satellite concourse A380 stands
    for (const [z, len] of [[6.2, 28], [-1.2, 22]] as const) {
      addBox(len, 2.8, 3.8, 0, 1.4, z, mats.terminalMat);
      addBox(len - 0.6, 1.6, 4.0, 0, 1.5, z, mats.glassMat);
      const wingRoof = new THREE.Mesh(
        new THREE.CylinderGeometry(2.5, 2.5, len + 1.5, 20, 1, false, 0, Math.PI),
        mats.silverRoofMat
      );
      wingRoof.rotation.z = Math.PI / 2;
      wingRoof.scale.set(1, 0.42, 1.08);
      wingRoof.position.set(0, 2.82, z);
      group.add(wingRoof);
    }
    // Connector bridge
    addBox(3.6, 1.8, 6.2, 0, 1.1, 2.5, mats.glassMat);
    placeGateAircraft(group, -8.5, -5.8, Math.PI, fleet[0], [-8.5, -3.0], isSoftwareGl);
    placeGateAircraft(group, -2.8, -5.8, Math.PI, fleet[1], [-2.8, -3.0], isSoftwareGl);
    placeGateAircraft(group, 3.2, -5.8, Math.PI, fleet[2], [3.2, -3.0], isSoftwareGl);
    placeGateAircraft(group, 8.6, -5.8, Math.PI, fleet[3], [8.6, -3.0], isSoftwareGl);
    return { towerPos: [17.0, 6.5], towerStyle: 'minaret' };
  }

  if (icao === 'KDFW') {
    // Dallas-Fort Worth: Iconic semi-circular horseshoe terminals flanking International Parkway spine
    const road = new THREE.Mesh(
      new THREE.PlaneGeometry(3.2, 30),
      new THREE.MeshStandardMaterial({ color: '#1E293B', roughness: 0.9 })
    );
    road.rotation.x = -Math.PI / 2;
    road.position.set(0, 0.04, 4);
    group.add(road);

    for (const side of [-1, 1]) {
      for (const zCenter of [0.5, 9.5]) {
        const arc = new THREE.Mesh(
          new THREE.TorusGeometry(4.6, 1.05, 8, 22, Math.PI * 0.9),
          mats.terminalMat
        );
        arc.rotation.x = Math.PI / 2;
        arc.rotation.z = side === -1 ? Math.PI * 0.55 : -Math.PI * 0.45;
        arc.scale.set(1, 1, 1.35);
        arc.position.set(side * 6.8, 1.2, zCenter);
        arc.castShadow = !isSoftwareGl;
        group.add(arc);
      }
    }
    placeGateAircraft(group, -13.2, -1.8, Math.PI * 0.65, fleet[0], [-10.8, -0.5], isSoftwareGl);
    placeGateAircraft(group, -13.2, 3.2, Math.PI * 0.35, fleet[1], [-10.8, 2.0], isSoftwareGl);
    placeGateAircraft(group, 13.2, -1.8, -Math.PI * 0.65, fleet[2], [10.8, -0.5], isSoftwareGl);
    placeGateAircraft(group, 13.2, 3.2, -Math.PI * 0.35, fleet[3], [10.8, 2.0], isSoftwareGl);
    return { towerPos: [0, 14.5], towerStyle: 'tall' };
  }

  if (icao === 'KDEN') {
    // Denver: Jeppesen white peaked tent roof + 3 parallel concourses (A, B, C)
    addBox(22, 3.2, 4.8, 0, 1.6, 9.2, mats.terminalMat);
    addBox(21.4, 1.8, 4.95, 0, 1.65, 9.2, mats.glassMat);
    const tentMat = new THREE.MeshStandardMaterial({ color: '#F8FAFC', roughness: 0.42 });
    for (let i = -3; i <= 3; i++) {
      const peak = new THREE.Mesh(new THREE.ConeGeometry(2.55, 2.8, 4), tentMat);
      peak.rotation.y = Math.PI / 4;
      peak.position.set(i * 2.9, 4.5, 9.2);
      peak.castShadow = !isSoftwareGl;
      group.add(peak);
    }
    // Concourses A, B, C
    for (const [cz, len] of [[3.5, 19], [-2.5, 22], [-8.2, 16]] as const) {
      addBox(len, 1.8, 1.9, 0, 0.9, cz, mats.terminalMat);
      addBox(len - 0.5, 0.95, 2.05, 0, 1.15, cz, mats.glassMat);
      addBox(len + 0.5, 0.25, 2.2, 0, 1.95, cz, mats.roofMat);
    }
    addBox(2.2, 1.6, 17, 0, 0.85, 0.2, mats.glassMat);
    placeGateAircraft(group, -7.2, -5.6, Math.PI, fleet[0], [-7.2, -3.4], isSoftwareGl);
    placeGateAircraft(group, 7.2, -5.6, Math.PI, fleet[1], [7.2, -3.4], isSoftwareGl);
    placeGateAircraft(group, -6.5, 0.6, Math.PI, fleet[2], [-6.5, 2.5], isSoftwareGl);
    placeGateAircraft(group, 6.5, 0.6, Math.PI, fleet[3], [6.5, 2.5], isSoftwareGl);
    return { towerPos: [15.5, 6.2], towerStyle: 'tall' };
  }

  if (icao === 'LTFM') {
    // Istanbul: Massive winged mega-terminal with 5 angled finger piers + tulip ATC tower
    addBox(26, 3.0, 5.4, 0, 1.5, 7.0, mats.terminalMat);
    addBox(25.2, 1.8, 5.55, 0, 1.6, 7.0, mats.glassMat);
    addBox(27.2, 0.5, 6.2, 0, 3.25, 7.0, mats.silverRoofMat);
    for (const [px, pz, rot] of [
      [-11.5, 1.2, 0.35],
      [-5.5, 1.5, 0.12],
      [0, 1.0, 0],
      [5.5, 1.5, -0.12],
      [11.5, 1.2, -0.35],
    ] as const) {
      addBox(2.2, 2.0, 7.5, px, 1.0, pz, mats.terminalMat, rot);
      addBox(2.35, 1.0, 7.0, px, 1.2, pz, mats.glassMat, rot);
    }
    placeGateAircraft(group, -8.5, -3.2, Math.PI, fleet[0], [-5.5, -1.5], isSoftwareGl);
    placeGateAircraft(group, -2.5, -3.5, Math.PI, fleet[1], [0, -2.2], isSoftwareGl);
    placeGateAircraft(group, 3.2, -3.5, Math.PI, fleet[2], [5.5, -1.5], isSoftwareGl);
    placeGateAircraft(group, 9.2, -3.2, Math.PI, fleet[3], [11.5, -1.5], isSoftwareGl);
    return { towerPos: [16.5, 10.2], towerStyle: 'tulip' };
  }

  if (icao === 'EGLL') {
    // London Heathrow: Terminal 5 sweeping wave arch + satellite piers 5B/5C
    addBox(21, 3.2, 4.8, 0, 1.6, 7.2, mats.terminalMat);
    addBox(20.4, 2.1, 4.95, 0, 1.7, 7.2, mats.glassMat);
    const archGeo = new THREE.CylinderGeometry(4.0, 4.0, 23.2, 24, 1, false, 0, Math.PI);
    archGeo.rotateZ(Math.PI / 2);
    const arch = new THREE.Mesh(archGeo, mats.roofMat);
    arch.scale.set(1, 0.34, 0.85);
    arch.position.set(0, 3.22, 7.2);
    arch.castShadow = !isSoftwareGl;
    group.add(arch);

    // Satellites T5B & T5C
    for (const sz of [1.2, -4.6]) {
      addBox(16, 2.1, 2.0, 0, 1.05, sz, mats.terminalMat);
      addBox(15.5, 1.15, 2.15, 0, 1.25, sz, mats.glassMat);
      addBox(16.6, 0.25, 2.35, 0, 2.22, sz, mats.roofMat);
    }
    placeGateAircraft(group, -6.2, -7.8, Math.PI, fleet[0], [-6.2, -5.5], isSoftwareGl);
    placeGateAircraft(group, 0.2, -7.8, Math.PI, fleet[1], [0.2, -5.5], isSoftwareGl);
    placeGateAircraft(group, 6.2, -7.8, Math.PI, fleet[2], [6.2, -5.5], isSoftwareGl);
    placeGateAircraft(group, -5.5, -1.6, Math.PI, fleet[3], [-5.5, 0.3], isSoftwareGl);
    return { towerPos: [15.5, 8.8], towerStyle: 'tall' };
  }

  if (icao === 'KLAX') {
    // Los Angeles: U-shaped horseshoe loop + iconic parabolic Theme Building + Tom Bradley wings
    const horseshoe = new THREE.Mesh(
      new THREE.TorusGeometry(9.5, 1.25, 6, 36, Math.PI),
      new THREE.MeshStandardMaterial({ color: '#1E293B', roughness: 0.9 })
    );
    horseshoe.rotation.x = Math.PI / 2;
    horseshoe.rotation.z = Math.PI;
    horseshoe.position.set(0, 0.05, 8.5);
    group.add(horseshoe);

    // Tom Bradley International Terminal (west end)
    addBox(4.2, 3.0, 14, -10.2, 1.5, 3.2, mats.terminalMat);
    addBox(4.35, 1.6, 13.4, -10.2, 1.65, 3.2, mats.glassMat);
    addBox(4.8, 0.4, 14.6, -10.2, 3.15, 3.2, mats.silverRoofMat);

    // North & South satellite piers
    for (const side of [-1, 1]) {
      addBox(12.5, 2.2, 2.4, 1.5, 1.1, 3.2 + side * 6.0, mats.terminalMat);
      addBox(12.0, 1.15, 2.55, 1.5, 1.25, 3.2 + side * 6.0, mats.glassMat);
    }

    // Iconic Theme Building parabolic arches in center of horseshoe
    const theme = new THREE.Group();
    theme.position.set(0.5, 0, 5.2);
    const saucer = new THREE.Mesh(
      new THREE.SphereGeometry(2.1, 20, 12),
      new THREE.MeshStandardMaterial({ color: '#F8FAFC', roughness: 0.3 })
    );
    saucer.scale.set(1.25, 0.34, 1.25);
    saucer.position.y = 3.0;
    theme.add(saucer);
    for (let a = 0; a < 2; a++) {
      const arch = new THREE.Mesh(
        new THREE.TorusGeometry(4.1, 0.25, 10, 32, Math.PI),
        new THREE.MeshStandardMaterial({ color: '#E2E8F0', roughness: 0.28 })
      );
      arch.rotation.y = (a * Math.PI) / 2;
      theme.add(arch);
    }
    group.add(theme);

    placeGateAircraft(group, -14.8, 0.4, Math.PI * 0.5, fleet[0], [-12.2, 0.4], isSoftwareGl);
    placeGateAircraft(group, -14.8, 5.8, Math.PI * 0.5, fleet[1], [-12.2, 5.8], isSoftwareGl);
    placeGateAircraft(group, -2.2, -5.8, Math.PI, fleet[2], [-2.2, -3.5], isSoftwareGl);
    placeGateAircraft(group, 4.8, -5.8, Math.PI, fleet[3], [4.8, -3.5], isSoftwareGl);
    return { towerPos: [6.5, 4.8], towerStyle: 'tall' };
  }

  if (icao === 'RJTT') {
    // Tokyo Haneda: Reclaimed island seawall edge + curving Terminals 1, 2, 3
    const seawall = new THREE.Mesh(
      new THREE.BoxGeometry(72, 0.7, 1.4),
      new THREE.MeshStandardMaterial({ color: '#475569', roughness: 0.88 })
    );
    seawall.position.set(12, 0.2, -28);
    group.add(seawall);

    for (const [tx, tz, len, rot] of [
      [-6.5, 4.2, 16, 0.14],
      [7.8, 3.0, 15, -0.14],
      [0, -4.2, 18, 0],
    ] as const) {
      addBox(len, 2.4, 3.0, tx, 1.2, tz, mats.terminalMat, rot);
      addBox(len - 0.5, 1.25, 3.15, tx, 1.4, tz, mats.glassMat, rot);
      addBox(len + 0.6, 0.3, 3.4, tx, 2.55, tz, mats.roofMat, rot);
    }
    placeGateAircraft(group, -6.2, -7.8, Math.PI, fleet[0], [-6.2, -5.6], isSoftwareGl);
    placeGateAircraft(group, -0.8, -7.8, Math.PI, fleet[1], [-0.8, -5.6], isSoftwareGl);
    placeGateAircraft(group, 5.2, -7.8, Math.PI, fleet[2], [5.2, -5.6], isSoftwareGl);
    placeGateAircraft(group, 9.8, -0.2, Math.PI, fleet[3], [9.8, 1.6], isSoftwareGl);
    return { towerPos: [16.2, 8.2], towerStyle: 'tall' };
  }

  if (icao === 'VIDP') {
    // New Delhi: Sweeping Terminal 3 headhouse + angled lotus finger piers
    addBox(22, 3.0, 5.0, 0, 1.5, 6.2, mats.terminalMat);
    addBox(21.4, 1.7, 5.15, 0, 1.6, 6.2, mats.glassMat);
    addBox(23.5, 0.45, 5.8, 0, 3.22, 6.2, mats.silverRoofMat);
    for (const [px, pz, rot] of [
      [-8.5, 0.2, 0.25],
      [0, -0.2, 0],
      [8.5, 0.2, -0.25],
    ] as const) {
      addBox(2.4, 2.1, 8.4, px, 1.05, pz, mats.terminalMat, rot);
      addBox(2.55, 1.1, 7.9, px, 1.25, pz, mats.glassMat, rot);
    }
    placeGateAircraft(group, -10.8, -4.8, Math.PI, fleet[0], [-9.2, -3.2], isSoftwareGl);
    placeGateAircraft(group, -3.2, -5.2, Math.PI, fleet[1], [-1.0, -3.6], isSoftwareGl);
    placeGateAircraft(group, 3.4, -5.2, Math.PI, fleet[2], [1.0, -3.6], isSoftwareGl);
    placeGateAircraft(group, 10.6, -4.6, Math.PI, fleet[3], [9.2, -3.2], isSoftwareGl);
    return { towerPos: [15.5, 8.5], towerStyle: 'standard' };
  }

  // ZGGG (Guangzhou) & fallback: Twin-spine terminal with sweeping dragonfly piers
  addBox(24, 3.0, 4.8, 0, 1.5, 6.2, mats.terminalMat);
  addBox(23.4, 1.7, 4.95, 0, 1.6, 6.2, mats.glassMat);
  addBox(25.2, 0.4, 5.6, 0, 3.2, 6.2, mats.silverRoofMat);
  for (const side of [-1, 1]) {
    addBox(12.5, 2.0, 2.2, side * 6.5, 1.0, 0.8, mats.terminalMat, side * -0.22);
    addBox(12.0, 1.05, 2.35, side * 6.5, 1.2, 0.8, mats.glassMat, side * -0.22);
  }
  placeGateAircraft(group, -8.8, -3.2, Math.PI, fleet[0], [-8.2, -0.5], isSoftwareGl);
  placeGateAircraft(group, -3.2, -3.8, Math.PI, fleet[1], [-3.2, -1.2], isSoftwareGl);
  placeGateAircraft(group, 3.2, -3.8, Math.PI, fleet[2], [3.2, -1.2], isSoftwareGl);
  placeGateAircraft(group, 8.8, -3.2, Math.PI, fleet[3], [8.2, -0.5], isSoftwareGl);
  return { towerPos: [14.8, 9.5], towerStyle: 'standard' };
}
