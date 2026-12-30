import { useEffect, useRef, useState } from 'react';
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { ChevronDown, ChevronUp, Compass, Plane, TowerControl, Eye, Layers, X } from 'lucide-react';
import type { TopAirport3D } from '../data/topAirports3d';
import type { AircraftCategory } from '../lib/aircraftTypes';
import { formatSpecSummary, resolveAircraftSpec, type AircraftSpec } from '../lib/aircraftSpecs';
import { createDetailedAircraft } from './airport3d/aircraftBuilder';
import { buildStructuredTerminalComplex } from './airport3d/airportLayouts';

export interface SceneFlight {
  icao24: string;
  callsign: string;
  typeCode: string | null;
  lat: number;
  lon: number;
  altM: number | null;
  velocityMs: number | null;
  headingDeg: number | null;
  onGround: boolean;
  category: AircraftCategory;
}

export interface SceneRoutePoint {
  lat: number;
  lon: number;
  label: string;
}

export interface SceneRoute {
  origin: SceneRoutePoint | null;
  destination: SceneRoutePoint | null;
}

interface Airport3DSceneProps {
  airport: TopAirport3D;
  flights: SceneFlight[];
  selectedIcao: string | null;
  route: SceneRoute | null;
  onSelectFlight: (icao24: string) => void;
}

type CameraPresetId = 'overview' | 'gates' | 'tower' | 'approach' | 'top';

interface CameraPreset {
  id: CameraPresetId;
  label: string;
  pos: [number, number, number];
  target: [number, number, number];
}

const CAMERA_PRESETS: CameraPreset[] = [
  { id: 'overview', label: 'Overview', pos: [42, 26, 48], target: [0, 1.5, 2] },
  { id: 'gates', label: 'Gates & Fleet', pos: [14, 7.2, -16], target: [0, 1.2, -2] },
  { id: 'tower', label: 'ATC Tower', pos: [26, 13, 18], target: [13, 7.0, 8] },
  { id: 'approach', label: 'Approach', pos: [-48, 12, 14], target: [0, 1.5, 0] },
  { id: 'top', label: 'Top-Down', pos: [0, 88, 12], target: [0, 0, 0] },
];

/** 1 world unit = 100 m near the airport model */
const UNITS_PER_METRE = 1 / 100;
/** 1 degree of latitude ≈ 111.32 km → world units at true local scale */
const UNITS_PER_DEG = 1113.2;

const CATEGORY_COLOR: Record<AircraftCategory, string> = {
  a380: '#1F5BFF',
  quadHeavy: '#0284C7',
  wideTwin: '#0EA5E9',
  narrowJet: '#38BDF8',
  military: '#64748B',
  small: '#94A3B8',
  heli: '#F59E0B',
};

// Reusable temp math objects (zero GC in render loop)
const _tmpTargetPos = new THREE.Vector3();
const _tmpTargetLook = new THREE.Vector3();
const _dummy = new THREE.Object3D();
const _tintColor = new THREE.Color();

interface InspectedSpec {
  title: string;
  spec: AircraftSpec;
  parked: boolean;
}

interface SceneContext {
  scene: THREE.Scene;
  camera: THREE.PerspectiveCamera;
  renderer: THREE.WebGLRenderer;
  controls: OrbitControls;
  airportGroup: THREE.Group;
  dynamicGroup: THREE.Group;
  dispose: () => void;
  flyToPreset: (preset: CameraPreset) => void;
}

function detectSoftwareGl(): boolean {
  try {
    const gl = document.createElement('canvas').getContext('webgl2');
    if (!gl) return true;
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    const param = ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER;
    const gpu = String(gl.getParameter(param));
    gl.getExtension('WEBGL_lose_context')?.loseContext();
    return /SwiftShader|llvmpipe|softpipe|Software|Basic Render/i.test(gpu);
  } catch {
    return true;
  }
}

function disposeObject(obj: THREE.Object3D) {
  obj.traverse((child) => {
    const mesh = child as THREE.Mesh;
    if (mesh.geometry) mesh.geometry.dispose();
    const material = (mesh as unknown as { material?: THREE.Material | THREE.Material[] }).material;
    if (Array.isArray(material)) {
      material.forEach((m) => {
        const sm = m as THREE.MeshStandardMaterial;
        if (sm.map) sm.map.dispose();
        if (sm.emissiveMap) sm.emissiveMap.dispose();
        m.dispose();
      });
    } else if (material) {
      const sm = material as THREE.MeshStandardMaterial;
      if (sm.map) sm.map.dispose();
      if (sm.emissiveMap) sm.emissiveMap.dispose();
      material.dispose();
    }
  });
}

function makeGrassTexture(maxAniso: number, desert: boolean): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 512;
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = desert ? '#3B3426' : '#193524';
  ctx.fillRect(0, 0, 512, 512);
  for (let i = 0; i < 16; i++) {
    ctx.fillStyle = i % 2 === 0
      ? (desert ? 'rgba(255,235,200,0.04)' : 'rgba(90,180,120,0.07)')
      : (desert ? 'rgba(20,15,10,0.06)' : 'rgba(5,20,12,0.09)');
    ctx.fillRect(i * 32, 0, 32, 512);
  }
  for (let i = 0; i < 3200; i++) {
    const x = (i * 73) % 512;
    const y = (i * 197 + Math.floor(i / 7) * 31) % 512;
    ctx.fillStyle = i % 3 === 0
      ? (desert ? 'rgba(210,180,130,0.12)' : 'rgba(110,190,115,0.1)')
      : 'rgba(0,0,0,0.12)';
    ctx.fillRect(x, y, 2, 2);
  }
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(14, 14);
  tex.anisotropy = maxAniso;
  return tex;
}

function makeApronTexture(maxAniso: number): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 512;
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = '#334155';
  ctx.fillRect(0, 0, 512, 512);
  ctx.strokeStyle = 'rgba(15, 23, 42, 0.35)';
  ctx.lineWidth = 2;
  for (let x = 0; x <= 512; x += 64) {
    ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, 512); ctx.stroke();
  }
  for (let y = 0; y <= 512; y += 64) {
    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(512, y); ctx.stroke();
  }
  ctx.strokeStyle = '#FACC15';
  ctx.lineWidth = 4;
  ctx.beginPath(); ctx.moveTo(0, 210); ctx.lineTo(512, 210); ctx.stroke();
  ctx.strokeStyle = 'rgba(250, 204, 21, 0.85)';
  ctx.lineWidth = 2.5;
  for (let s = 56; s < 512; s += 90) {
    ctx.beginPath(); ctx.moveTo(s, 210); ctx.lineTo(s, 390); ctx.stroke();
    ctx.strokeStyle = 'rgba(239, 68, 68, 0.55)';
    ctx.strokeRect(s - 30, 270, 60, 125);
    ctx.strokeStyle = 'rgba(250, 204, 21, 0.85)';
  }
  for (let i = 0; i < 65; i++) {
    const x = (i * 89) % 512;
    const y = (i * 47) % 512;
    ctx.fillStyle = 'rgba(15, 23, 42, 0.14)';
    ctx.fillRect(x, y, 18, 4);
  }
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = maxAniso;
  return tex;
}

function makeRunwayTexture(ident: string, maxAniso: number): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 1024;
  const ctx = c.getContext('2d')!;
  ctx.fillStyle = '#1E293B';
  ctx.fillRect(0, 0, 256, 1024);

  for (let i = 0; i < 1600; i++) {
    const x = (i * 53) % 256;
    const y = (i * 113) % 1024;
    ctx.fillStyle = i % 2 === 0 ? 'rgba(255,255,255,0.03)' : 'rgba(0,0,0,0.08)';
    ctx.fillRect(x, y, 2, 3);
  }
  ctx.fillStyle = 'rgba(8, 12, 20, 0.55)';
  ctx.fillRect(58, 120, 140, 190);
  ctx.fillRect(58, 714, 140, 190);

  ctx.fillStyle = '#F8FAFC';
  ctx.fillRect(14, 0, 6, 1024);
  ctx.fillRect(236, 0, 6, 1024);
  for (let y = 140; y < 884; y += 52) {
    ctx.fillRect(123, y, 10, 28);
  }
  for (const baseY of [20, 948]) {
    for (let k = 0; k < 8; k++) {
      ctx.fillRect(34 + k * 24, baseY, 13, 56);
    }
  }
  for (const ay of [220, 748]) {
    ctx.fillRect(52, ay, 30, 58);
    ctx.fillRect(174, ay, 30, 58);
  }

  const parts = ident.split('/');
  ctx.fillStyle = '#F8FAFC';
  ctx.font = 'bold 42px "JetBrains Mono", monospace';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText((parts[0] || '09').slice(0, 3), 128, 118);
  ctx.save();
  ctx.translate(128, 906);
  ctx.rotate(Math.PI);
  ctx.fillText((parts[1] || '27').slice(0, 3), 0, 0);
  ctx.restore();

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = maxAniso;
  return tex;
}

function makeTerminalGlassTexture(maxAniso: number): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 128;
  const ctx = c.getContext('2d')!;
  const grad = ctx.createLinearGradient(0, 0, 0, 128);
  grad.addColorStop(0, '#1E3A8A');
  grad.addColorStop(0.5, '#0F2557');
  grad.addColorStop(1, '#1E293B');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 512, 128);
  for (let x = 0; x < 512; x += 16) {
    const lit = (x / 16) % 3 !== 0;
    ctx.fillStyle = lit ? 'rgba(253, 230, 138, 0.34)' : 'rgba(56, 189, 248, 0.22)';
    ctx.fillRect(x + 2, 18, 12, 34);
    ctx.fillStyle = (x / 16) % 2 === 0 ? 'rgba(186, 230, 253, 0.28)' : 'rgba(253, 224, 71, 0.24)';
    ctx.fillRect(x + 2, 68, 12, 40);
  }
  ctx.fillStyle = '#0B162C';
  for (let x = 0; x < 512; x += 16) {
    ctx.fillRect(x, 0, 2, 128);
  }
  ctx.fillRect(0, 58, 512, 6);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = THREE.RepeatWrapping;
  tex.anisotropy = maxAniso;
  return tex;
}

function makeLabelSprite(text: string, color = '#E2F2FF', scale = 1): THREE.Sprite {
  const canvas = document.createElement('canvas');
  canvas.width = 512;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (ctx) {
    ctx.clearRect(0, 0, 512, 128);
    ctx.font = 'bold 48px "DM Sans", Arial, sans-serif';
    const width = Math.min(496, ctx.measureText(text).width + 48);
    ctx.fillStyle = 'rgba(6, 17, 42, 0.86)';
    const x0 = (512 - width) / 2;
    ctx.beginPath();
    ctx.roundRect(x0, 22, width, 84, 28);
    ctx.fill();
    ctx.strokeStyle = 'rgba(148, 197, 255, 0.45)';
    ctx.lineWidth = 3;
    ctx.stroke();
    ctx.fillStyle = color;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(text, 256, 66, 470);
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  const mat = new THREE.SpriteMaterial({ map: tex, transparent: true, depthTest: false });
  const sprite = new THREE.Sprite(mat);
  sprite.scale.set(7.4 * scale, 1.85 * scale, 1);
  sprite.renderOrder = 10;
  return sprite;
}

function buildAirportModel(airport: TopAirport3D, maxAniso: number, isSoftwareGl: boolean): THREE.Group {
  const group = new THREE.Group();
  const isDesert = airport.icao === 'OMDB';
  const hasBayWater = airport.icao === 'RJTT';

  // Extended natural airfield ground plane
  const grassTex = makeGrassTexture(maxAniso, isDesert);
  const grass = new THREE.Mesh(
    new THREE.CircleGeometry(140, 64),
    new THREE.MeshStandardMaterial({ map: grassTex, roughness: 0.96, metalness: 0.02 })
  );
  grass.rotation.x = -Math.PI / 2;
  grass.position.y = -0.02;
  grass.receiveShadow = true;
  group.add(grass);

  if (hasBayWater) {
    const bay = new THREE.Mesh(
      new THREE.PlaneGeometry(340, 140),
      new THREE.MeshStandardMaterial({ color: '#0C3B5E', roughness: 0.16, metalness: 0.72 })
    );
    bay.rotation.x = -Math.PI / 2;
    bay.position.set(60, -0.01, -98);
    group.add(bay);
  }

  // Apron concrete slab with yellow taxiway lines & red safety stand boxes
  const apronTex = makeApronTexture(maxAniso);
  const apron = new THREE.Mesh(
    new THREE.PlaneGeometry(40, 24),
    new THREE.MeshStandardMaterial({
      map: apronTex,
      roughness: 0.88,
      metalness: 0.06,
      polygonOffset: true,
      polygonOffsetFactor: -1,
      polygonOffsetUnits: -1,
    })
  );
  apron.rotation.x = -Math.PI / 2;
  apron.position.set(0, 0.02, 1.5);
  apron.receiveShadow = true;
  group.add(apron);

  // Secondary cargo apron
  const cargoApron = new THREE.Mesh(
    new THREE.PlaneGeometry(14, 9),
    new THREE.MeshStandardMaterial({ color: '#334155', roughness: 0.92 })
  );
  cargoApron.rotation.x = -Math.PI / 2;
  cargoApron.position.set(-26, 0.018, 8);
  cargoApron.receiveShadow = true;
  group.add(cargoApron);

  const glassTex = makeTerminalGlassTexture(maxAniso);
  const mats = {
    terminalMat: new THREE.MeshStandardMaterial({ color: '#CBD5E1', metalness: 0.25, roughness: 0.45 }),
    glassMat: new THREE.MeshStandardMaterial({
      map: glassTex,
      metalness: 0.65,
      roughness: 0.14,
      emissive: '#38BDF8',
      emissiveIntensity: 0.18,
    }),
    roofMat: new THREE.MeshStandardMaterial({ color: '#E2E8F0', metalness: 0.35, roughness: 0.4 }),
    silverRoofMat: new THREE.MeshStandardMaterial({ color: '#E2E8F0', metalness: 0.72, roughness: 0.22 }),
    darkMat: new THREE.MeshStandardMaterial({ color: '#0F172A', roughness: 0.4, metalness: 0.5 }),
  };

  // Distinct structured terminal complex + parked type-accurate hub fleet
  const { towerPos, towerStyle } = buildStructuredTerminalComplex(group, airport.icao, mats, isSoftwareGl);

  // Maintenance hangars + fuel farm tanks on cargo side
  for (let h = 0; h < 2; h++) {
    const hangar = new THREE.Mesh(
      new THREE.BoxGeometry(5.2, 2.5, 4.4),
      new THREE.MeshStandardMaterial({ color: '#64748B', roughness: 0.65, metalness: 0.35 })
    );
    hangar.position.set(-23.5 - h * 6.5, 1.25, 8.2);
    hangar.castShadow = !isSoftwareGl;
    group.add(hangar);
    const door = new THREE.Mesh(new THREE.PlaneGeometry(4.2, 1.85), mats.darkMat);
    door.position.set(-23.5 - h * 6.5, 0.95, 5.99);
    group.add(door);
  }
  const tankMat = new THREE.MeshStandardMaterial({ color: '#E2E8F0', metalness: 0.55, roughness: 0.32 });
  for (let t = 0; t < 3; t++) {
    const tank = new THREE.Mesh(new THREE.CylinderGeometry(1.1, 1.1, 1.5, 16), tankMat);
    tank.position.set(22 + t * 2.8, 0.75, 11);
    tank.castShadow = !isSoftwareGl;
    group.add(tank);
  }

  // Bespoke ATC Control Tower (tulip for IST, flared tall for LHR/ATL/DEN/DFW/LAX/HND, minaret for DXB)
  const towerGroup = new THREE.Group();
  towerGroup.position.set(towerPos[0], 0, towerPos[1]);
  const shaftMat = new THREE.MeshStandardMaterial({
    color: towerStyle === 'tulip' ? '#F8FAFC' : '#E2E8F0',
    roughness: 0.42,
    metalness: 0.22,
  });
  const towerH = towerStyle === 'tall' ? 9.8 : towerStyle === 'tulip' ? 10.6 : towerStyle === 'minaret' ? 9.4 : 8.2;
  const base = new THREE.Mesh(new THREE.CylinderGeometry(1.3, 1.65, 1.6, 12), shaftMat);
  base.position.y = 0.8;
  towerGroup.add(base);

  if (towerStyle === 'tulip') {
    const tulipPts = [
      new THREE.Vector2(0.85, 0),
      new THREE.Vector2(0.62, towerH * 0.4),
      new THREE.Vector2(1.42, towerH * 0.78),
      new THREE.Vector2(1.02, towerH * 0.92),
      new THREE.Vector2(1.25, towerH),
    ];
    const shaft = new THREE.Mesh(new THREE.LatheGeometry(tulipPts, 18), shaftMat);
    shaft.position.y = 1.2;
    shaft.castShadow = !isSoftwareGl;
    towerGroup.add(shaft);
  } else {
    const shaft = new THREE.Mesh(new THREE.CylinderGeometry(0.6, 0.98, towerH, 14), shaftMat);
    shaft.position.y = towerH * 0.5 + 0.8;
    shaft.castShadow = !isSoftwareGl;
    towerGroup.add(shaft);
  }

  const gallery = new THREE.Mesh(new THREE.CylinderGeometry(1.25, 0.85, 0.5, 14), shaftMat);
  gallery.position.y = towerH + 0.8;
  towerGroup.add(gallery);
  const cab = new THREE.Mesh(new THREE.CylinderGeometry(1.54, 1.22, 1.85, 14), mats.glassMat);
  cab.position.y = towerH + 1.9;
  towerGroup.add(cab);
  const cabRoof = new THREE.Mesh(new THREE.CylinderGeometry(1.72, 1.56, 0.32, 14), mats.roofMat);
  cabRoof.position.y = towerH + 2.95;
  towerGroup.add(cabRoof);

  const radarDish = new THREE.Group();
  radarDish.name = 'atc-radar';
  radarDish.position.y = towerH + 3.45;
  radarDish.add(
    new THREE.Mesh(
      new THREE.BoxGeometry(1.65, 0.2, 0.14),
      new THREE.MeshStandardMaterial({ color: '#F8FAFC', metalness: 0.6, roughness: 0.2 })
    )
  );
  const beacon = new THREE.Mesh(
    new THREE.SphereGeometry(0.14, 8, 8),
    new THREE.MeshBasicMaterial({ color: '#EF4444' })
  );
  beacon.position.y = 0.45;
  beacon.name = 'tower-beacon';
  radarDish.add(beacon);
  towerGroup.add(radarDish);
  group.add(towerGroup);

  // Textured Runways + edge lights + approach light bars
  const edgeMat = new THREE.MeshBasicMaterial({ color: '#38BDF8' });
  const appLightMat = new THREE.MeshBasicMaterial({ color: '#FDE047' });
  const greenThreshMat = new THREE.MeshBasicMaterial({ color: '#22C55E' });
  for (const rwy of airport.runways) {
    const lengthU = rwy.lengthM * UNITS_PER_METRE;
    const widthU = 0.72;
    const cx = rwy.xM * UNITS_PER_METRE;
    const cz = -(rwy.zM * UNITS_PER_METRE);
    const headingRad = THREE.MathUtils.degToRad(rwy.headingDeg);

    const rwyGroup = new THREE.Group();
    rwyGroup.position.set(cx, 0.055, cz);
    rwyGroup.rotation.y = -headingRad;

    const rwyTex = makeRunwayTexture(rwy.ident, maxAniso);
    const strip = new THREE.Mesh(
      new THREE.BoxGeometry(widthU, 0.12, lengthU),
      new THREE.MeshStandardMaterial({
        map: rwyTex,
        roughness: 0.86,
        metalness: 0.05,
        polygonOffset: true,
        polygonOffsetFactor: -1,
        polygonOffsetUnits: -1,
      })
    );
    strip.receiveShadow = true;
    rwyGroup.add(strip);

    for (const side of [-1, 1]) {
      const edge = new THREE.Mesh(new THREE.BoxGeometry(0.04, 0.04, lengthU), edgeMat);
      edge.position.set(side * (widthU / 2 + 0.05), 0.075, 0);
      rwyGroup.add(edge);
    }
    for (const end of [-1, 1]) {
      const thresh = new THREE.Mesh(new THREE.BoxGeometry(widthU + 0.08, 0.04, 0.06), greenThreshMat);
      thresh.position.set(0, 0.08, end * (lengthU / 2 + 0.05));
      rwyGroup.add(thresh);
      for (let a = 1; a <= 4; a++) {
        const barW = a === 2 ? 0.95 : 0.42;
        const bar = new THREE.Mesh(new THREE.BoxGeometry(barW, 0.035, 0.06), appLightMat);
        bar.position.set(0, 0.08, end * (lengthU / 2 + 0.65 * a));
        rwyGroup.add(bar);
      }
    }
    rwyGroup.userData.ident = rwy.ident;
    group.add(rwyGroup);
  }

  // Instanced airfield perimeter trees (for non-desert hubs)
  if (!isDesert) {
    const treeCount = 72;
    const crownGeo = new THREE.ConeGeometry(0.85, 2.2, 7);
    crownGeo.translate(0, 1.5, 0);
    const trunkGeo = new THREE.CylinderGeometry(0.14, 0.18, 0.85, 6);
    trunkGeo.translate(0, 0.42, 0);
    const crowns = new THREE.InstancedMesh(
      crownGeo,
      new THREE.MeshStandardMaterial({ color: '#1E5B37', roughness: 0.92 }),
      treeCount
    );
    const trunks = new THREE.InstancedMesh(
      trunkGeo,
      new THREE.MeshStandardMaterial({ color: '#5C4033', roughness: 0.96 }),
      treeCount
    );
    for (let i = 0; i < treeCount; i++) {
      const angle = (i / treeCount) * Math.PI * 2 + (i % 3) * 0.08;
      const dist = 42 + ((i * 19) % 24);
      const tx = Math.cos(angle) * dist;
      const tz = Math.sin(angle) * dist;
      const s = 0.85 + ((i * 37) % 30) / 100;
      _dummy.position.set(tx, 0, tz);
      _dummy.rotation.set(0, i * 1.1, 0);
      _dummy.scale.setScalar(s);
      _dummy.updateMatrix();
      crowns.setMatrixAt(i, _dummy.matrix);
      trunks.setMatrixAt(i, _dummy.matrix);
      _tintColor.setHSL(0.36 + ((i * 13) % 8) * 0.008, 0.42, 0.25 + ((i * 7) % 10) * 0.012);
      crowns.setColorAt(i, _tintColor);
    }
    crowns.instanceMatrix.needsUpdate = true;
    trunks.instanceMatrix.needsUpdate = true;
    if (crowns.instanceColor) crowns.instanceColor.needsUpdate = true;
    crowns.computeBoundingSphere();
    trunks.computeBoundingSphere();
    group.add(trunks);
    group.add(crowns);
  }

  // Apron floodlight masts
  for (const lx of [-17, 0, 17]) {
    const mast = new THREE.Mesh(
      new THREE.CylinderGeometry(0.08, 0.12, 4.6, 6),
      new THREE.MeshStandardMaterial({ color: '#94A3B8', metalness: 0.7, roughness: 0.35 })
    );
    mast.position.set(lx, 2.3, 12.2);
    group.add(mast);
    const head = new THREE.Mesh(
      new THREE.BoxGeometry(0.85, 0.24, 0.35),
      new THREE.MeshBasicMaterial({ color: '#FEF9C3' })
    );
    head.position.set(lx, 4.65, 12.1);
    group.add(head);
  }

  const label = makeLabelSprite(`${airport.iata} · ${airport.city}`, '#7DD3FC', 1.45);
  label.position.set(0, 15.2, 6);
  group.add(label);

  return group;
}

function clearGroup(group: THREE.Group) {
  for (const child of [...group.children]) {
    group.remove(child);
    disposeObject(child);
  }
}

export function Airport3DScene({
  airport,
  flights,
  selectedIcao,
  route,
  onSelectFlight,
}: Airport3DSceneProps) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const ctxRef = useRef<SceneContext | null>(null);
  const [webglError, setWebglError] = useState<string | null>(null);
  const [dockOpen, setDockOpen] = useState(true);
  const [activePreset, setActivePreset] = useState<CameraPresetId>('overview');
  const [inspected, setInspected] = useState<InspectedSpec | null>(null);

  const onSelectRef = useRef(onSelectFlight);
  onSelectRef.current = onSelectFlight;
  const selectedIcaoRef = useRef(selectedIcao);
  selectedIcaoRef.current = selectedIcao;

  useEffect(() => {
    setInspected(null);
  }, [airport.icao]);

  // Keep inspected readout synced when a live flight is selected from the sidebar list
  useEffect(() => {
    if (!selectedIcao) return;
    const fl = flights.find((f) => f.icao24 === selectedIcao);
    if (fl) {
      const spec = resolveAircraftSpec(fl.typeCode, fl.category);
      setInspected({ title: `${fl.callsign} · ${spec.label}`, spec, parked: false });
    }
  }, [selectedIcao, flights]);

  useEffect(() => {
    const container = containerRef.current;
    if (!container) return;

    const isSoftwareGl = detectSoftwareGl();
    let renderer: THREE.WebGLRenderer;
    try {
      renderer = new THREE.WebGLRenderer({
        antialias: !isSoftwareGl,
        powerPreference: 'high-performance',
      });
    } catch {
      setWebglError('WebGL is not available in this browser. The 3D model cannot be shown.');
      return;
    }
    setWebglError(null);

    const width = Math.max(container.clientWidth, 320);
    const height = Math.max(container.clientHeight, 320);
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.1;
    renderer.setPixelRatio(isSoftwareGl ? 1 : Math.min(window.devicePixelRatio || 1, 2));
    renderer.shadowMap.enabled = !isSoftwareGl;
    renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    renderer.setSize(width, height);
    renderer.domElement.style.display = 'block';
    renderer.domElement.style.width = '100%';
    renderer.domElement.style.height = '100%';
    container.appendChild(renderer.domElement);

    const maxAniso = renderer.capabilities.getMaxAnisotropy();

    const scene = new THREE.Scene();
    scene.background = new THREE.Color('#07132A');
    scene.fog = new THREE.Fog('#07132A', 130, 480);

    const pmremGenerator = new THREE.PMREMGenerator(renderer);
    scene.environment = pmremGenerator.fromScene(new RoomEnvironment(), 0.04).texture;
    pmremGenerator.dispose();

    const camera = new THREE.PerspectiveCamera(45, width / height, 0.5, 1600);
    camera.position.set(42, 26, 48);

    const hemi = new THREE.HemisphereLight('#BFDBFE', '#172554', 1.1);
    scene.add(hemi);
    const sun = new THREE.DirectionalLight('#FFF7ED', 1.85);
    sun.position.set(48, 72, 34);
    sun.castShadow = !isSoftwareGl;
    sun.shadow.mapSize.width = 1024;
    sun.shadow.mapSize.height = 1024;
    sun.shadow.camera.left = -45;
    sun.shadow.camera.right = 45;
    sun.shadow.camera.top = 45;
    sun.shadow.camera.bottom = -45;
    sun.shadow.camera.near = 10;
    sun.shadow.camera.far = 180;
    sun.shadow.bias = -0.0005;
    sun.shadow.normalBias = 0.02;
    scene.add(sun);
    const rim = new THREE.DirectionalLight('#38BDF8', 0.65);
    rim.position.set(-55, 28, -45);
    scene.add(rim);

    const ground = new THREE.Mesh(
      new THREE.PlaneGeometry(1400, 1400),
      new THREE.MeshStandardMaterial({ color: '#061124', roughness: 1 })
    );
    ground.rotation.x = -Math.PI / 2;
    ground.position.y = -0.22;
    scene.add(ground);

    const grid = new THREE.GridHelper(900, 90, '#1E3A8A', '#12264A');
    grid.position.y = -0.19;
    (grid.material as THREE.Material).transparent = true;
    (grid.material as THREE.Material).opacity = 0.25;
    scene.add(grid);

    const northSprite = makeLabelSprite('N ↑', '#93C5FD', 0.95);
    northSprite.position.set(0, 1.5, -78);
    scene.add(northSprite);

    const airportGroup = buildAirportModel(airport, maxAniso, isSoftwareGl);
    scene.add(airportGroup);

    const dynamicGroup = new THREE.Group();
    scene.add(dynamicGroup);

    const controls = new OrbitControls(camera, renderer.domElement);
    controls.enableDamping = !isSoftwareGl;
    controls.dampingFactor = 0.08;
    controls.minDistance = 10;
    controls.maxDistance = 680;
    controls.maxPolarAngle = Math.PI / 2 - 0.03;
    controls.target.set(0, 1.5, 2);
    controls.update();

    let transitionActive = false;
    const onControlStart = () => {
      transitionActive = false;
    };
    controls.addEventListener('start', onControlStart);

    const flyToPreset = (preset: CameraPreset) => {
      _tmpTargetPos.set(...preset.pos);
      _tmpTargetLook.set(...preset.target);
      transitionActive = true;
    };

    // Raycast click-to-select BOTH live flights and parked hub jets
    const raycaster = new THREE.Raycaster();
    const pointer = new THREE.Vector2();
    let downX = 0;
    let downY = 0;
    const onPointerDown = (e: PointerEvent) => {
      downX = e.clientX;
      downY = e.clientY;
    };
    const onPointerUp = (e: PointerEvent) => {
      if (Math.hypot(e.clientX - downX, e.clientY - downY) > 6) return;
      const rect = renderer.domElement.getBoundingClientRect();
      pointer.x = ((e.clientX - rect.left) / rect.width) * 2 - 1;
      pointer.y = -((e.clientY - rect.top) / rect.height) * 2 + 1;
      raycaster.setFromCamera(pointer, camera);

      const liveHits = raycaster.intersectObjects(dynamicGroup.children, true);
      for (const hit of liveHits) {
        let node: THREE.Object3D | null = hit.object;
        while (node && !node.userData?.icao24 && node.parent && node.parent !== dynamicGroup) {
          node = node.parent;
        }
        if (node?.userData?.icao24) {
          const icao = String(node.userData.icao24);
          if (icao !== selectedIcaoRef.current) onSelectRef.current(icao);
          return;
        }
      }

      const parkedHits = raycaster.intersectObjects(airportGroup.children, true);
      for (const hit of parkedHits) {
        let node: THREE.Object3D | null = hit.object;
        while (node && !node.userData?.parkedSpec && node.parent && node.parent !== airportGroup) {
          node = node.parent;
        }
        if (node?.userData?.parkedSpec) {
          const info = node.userData.parkedSpec as { name: string; spec: AircraftSpec };
          setInspected({ title: info.name, spec: info.spec, parked: true });
          return;
        }
      }
    };
    renderer.domElement.addEventListener('pointerdown', onPointerDown);
    renderer.domElement.addEventListener('pointerup', onPointerUp);

    const resize = () => {
      const w = Math.max(container.clientWidth, 320);
      const h = Math.max(container.clientHeight, 320);
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
      renderer.setSize(w, h);
    };
    const observer = new ResizeObserver(resize);
    observer.observe(container);

    if (!isSoftwareGl) {
      renderer.compile(scene, camera);
    }

    let frameId = 0;
    let disposed = false;
    let lastTime = performance.now();

    function afterDraw(cb: () => void) {
      const gl = renderer.getContext() as WebGL2RenderingContext;
      const sync = gl.fenceSync?.(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
      gl.flush();
      const poll = () => {
        if (disposed) return;
        const status = sync && gl.getSyncParameter(sync, gl.SYNC_STATUS);
        if (status === gl.UNSIGNALED) {
          frameId = window.setTimeout(poll, 5);
        } else {
          if (sync) gl.deleteSync(sync);
          frameId = window.setTimeout(cb, 80);
        }
      };
      frameId = window.setTimeout(poll, 5);
    }

    const animate = () => {
      if (disposed) return;
      const now = performance.now();
      const dt = Math.min((now - lastTime) / 1000, 0.1);
      lastTime = now;
      const t = now / 1000;

      const radarDish = airportGroup.getObjectByName('atc-radar');
      if (radarDish) radarDish.rotation.y += dt * 1.4;

      const towerBeacon = airportGroup.getObjectByName('tower-beacon');
      if (towerBeacon) towerBeacon.visible = Math.sin(t * 3.5) > -0.25;

      // Spin propellers, helicopter rotors, and active beacons
      dynamicGroup.traverse((obj) => {
        if (obj.name === 'prop-rotor') obj.rotation.z += dt * 18;
        else if (obj.name === 'heli-rotor') obj.rotation.y += dt * 16;
        else if (obj.name === 'engine-fan') obj.rotation.z += dt * 12;
        else if (obj.name === 'selection-ring') obj.scale.setScalar(1 + Math.sin(t * 3.2) * 0.08);
      });

      if (transitionActive) {
        camera.position.x = THREE.MathUtils.damp(camera.position.x, _tmpTargetPos.x, 5.5, dt);
        camera.position.y = THREE.MathUtils.damp(camera.position.y, _tmpTargetPos.y, 5.5, dt);
        camera.position.z = THREE.MathUtils.damp(camera.position.z, _tmpTargetPos.z, 5.5, dt);
        controls.target.x = THREE.MathUtils.damp(controls.target.x, _tmpTargetLook.x, 5.5, dt);
        controls.target.y = THREE.MathUtils.damp(controls.target.y, _tmpTargetLook.y, 5.5, dt);
        controls.target.z = THREE.MathUtils.damp(controls.target.z, _tmpTargetLook.z, 5.5, dt);
        if (camera.position.distanceTo(_tmpTargetPos) < 0.15 && controls.target.distanceTo(_tmpTargetLook) < 0.1) {
          transitionActive = false;
        }
      }

      controls.update();
      renderer.render(scene, camera);

      if (isSoftwareGl) {
        afterDraw(animate);
      } else {
        frameId = window.requestAnimationFrame(animate);
      }
    };
    animate();

    ctxRef.current = {
      scene,
      camera,
      renderer,
      controls,
      airportGroup,
      dynamicGroup,
      flyToPreset,
      dispose: () => {
        disposed = true;
        window.cancelAnimationFrame(frameId);
        window.clearTimeout(frameId);
        observer.disconnect();
        controls.removeEventListener('start', onControlStart);
        renderer.domElement.removeEventListener('pointerdown', onPointerDown);
        renderer.domElement.removeEventListener('pointerup', onPointerUp);
        controls.dispose();
        clearGroup(dynamicGroup);
        clearGroup(airportGroup);
        grid.geometry.dispose();
        (grid.material as THREE.Material).dispose();
        ground.geometry.dispose();
        (ground.material as THREE.Material).dispose();
        if (scene.environment) scene.environment.dispose();
        renderer.dispose();
        if (renderer.domElement.parentElement === container) {
          container.removeChild(renderer.domElement);
        }
      },
    };

    return () => {
      ctxRef.current?.dispose();
      ctxRef.current = null;
    };
  }, [airport]);

  // Update live aircraft + route arc with exact ICAO type dimensions
  useEffect(() => {
    const ctx = ctxRef.current;
    if (!ctx) return;
    const { dynamicGroup } = ctx;
    clearGroup(dynamicGroup);

    const cosLat = Math.cos(THREE.MathUtils.degToRad(airport.lat));
    const toLocal = (lat: number, lon: number): [number, number] => [
      (lon - airport.lon) * cosLat * UNITS_PER_DEG,
      -(lat - airport.lat) * UNITS_PER_DEG,
    ];

    for (const fl of flights) {
      const [x, z] = toLocal(fl.lat, fl.lon);
      if (Math.hypot(x, z) > 580) continue;
      const selected = fl.icao24 === selectedIcao;
      const color = selected ? '#F59E0B' : CATEGORY_COLOR[fl.category];
      const spec = resolveAircraftSpec(fl.typeCode, fl.category);
      const model = createDetailedAircraft(spec, color, selected, {
        showGear: fl.onGround || (fl.altM ?? 9999) < 500,
        unitScale: selected ? 1.45 : 1.15,
      });
      const altitudeU = fl.onGround
        ? 0
        : Math.min(1, Math.max(0, fl.altM ?? 0) / 12500) * 6.5 + 0.5;
      model.position.set(x, fl.onGround ? 0.06 : 0.14 + altitudeU, z);
      if (fl.headingDeg !== null && Number.isFinite(fl.headingDeg)) {
        model.rotation.y = -THREE.MathUtils.degToRad(fl.headingDeg);
      }
      model.userData.icao24 = fl.icao24;

      const labelText = selected
        ? `${fl.callsign} · ${spec.typeCode}`
        : fl.callsign;
      const label = makeLabelSprite(labelText, selected ? '#FDE68A' : '#E2F2FF', selected ? 1.15 : 0.78);
      label.position.set(0, Math.max(1.8, spec.tailHeightM * 0.075) + (fl.onGround ? 0 : altitudeU * 0.14), 0);
      model.add(label);
      dynamicGroup.add(model);

      if (!fl.onGround) {
        const stem = new THREE.Line(
          new THREE.BufferGeometry().setFromPoints([
            new THREE.Vector3(x, 0.05, z),
            new THREE.Vector3(x, model.position.y, z),
          ]),
          new THREE.LineBasicMaterial({
            color: selected ? '#F59E0B' : '#38BDF8',
            transparent: true,
            opacity: selected ? 0.7 : 0.28,
          })
        );
        dynamicGroup.add(stem);
      }
    }

    if (
      route?.origin &&
      route.destination &&
      Number.isFinite(route.origin.lat) &&
      Number.isFinite(route.origin.lon) &&
      Number.isFinite(route.destination.lat) &&
      Number.isFinite(route.destination.lon)
    ) {
      const [ox, oz] = [(route.origin.lon - airport.lon) * cosLat, -(route.origin.lat - airport.lat)];
      const [dx, dz] = [(route.destination.lon - airport.lon) * cosLat, -(route.destination.lat - airport.lat)];
      const midX = (ox + dx) / 2;
      const midZ = (oz + dz) / 2;
      const extent = Math.max(Math.abs(dx - ox), Math.abs(dz - oz), 0.0001);
      const fit = 32 / extent;
      const start = new THREE.Vector3((ox - midX) * fit, 0.4, (oz - midZ) * fit);
      const end = new THREE.Vector3((dx - midX) * fit, 0.4, (dz - midZ) * fit);
      const mid = new THREE.Vector3().addVectors(start, end).multiplyScalar(0.5);
      mid.y = 11 + start.distanceTo(end) * 0.16;
      const curve = new THREE.QuadraticBezierCurve3(start, mid, end);
      dynamicGroup.add(
        new THREE.Line(
          new THREE.BufferGeometry().setFromPoints(curve.getPoints(72)),
          new THREE.LineBasicMaterial({ color: '#38BDF8', transparent: true, opacity: 0.95 })
        )
      );
      const groundLine = new THREE.Line(
        new THREE.BufferGeometry().setFromPoints([
          new THREE.Vector3(start.x, 0.16, start.z),
          new THREE.Vector3(end.x, 0.16, end.z),
        ]),
        new THREE.LineDashedMaterial({ color: '#1F5BFF', dashSize: 1.2, gapSize: 1.2, transparent: true, opacity: 0.55 })
      );
      groundLine.computeLineDistances();
      dynamicGroup.add(groundLine);

      for (const [pt, col, text, textCol] of [
        [start, '#F59E0B', `${route.origin.label} ${route.origin.lat.toFixed(2)}°, ${route.origin.lon.toFixed(2)}°`, '#FDE68A'],
        [end, '#22D3EE', `${route.destination.label} ${route.destination.lat.toFixed(2)}°, ${route.destination.lon.toFixed(2)}°`, '#A5F3FC'],
      ] as const) {
        const marker = new THREE.Mesh(
          new THREE.SphereGeometry(0.85, 18, 12),
          new THREE.MeshStandardMaterial({ color: col, emissive: col, emissiveIntensity: 0.5 })
        );
        marker.position.copy(pt);
        dynamicGroup.add(marker);
        const lbl = makeLabelSprite(text, textCol, 1.0);
        lbl.position.set(pt.x, pt.y + 2.5, pt.z);
        dynamicGroup.add(lbl);
      }
    }
  }, [airport, flights, selectedIcao, route]);

  const handlePresetClick = (preset: CameraPreset) => {
    setActivePreset(preset.id);
    ctxRef.current?.flyToPreset(preset);
  };

  return (
    <div className="relative w-full h-full min-h-[380px] bg-[#07132A] overflow-hidden">
      <div ref={containerRef} className="absolute inset-0" />

      {/* Minimal Top-Left Hub Badge + Optional Clicked Aircraft Spec Readout */}
      <div className="absolute top-3.5 left-3.5 z-10 max-w-[340px] px-3.5 py-2 rounded-2xl bg-[#07132A]/92 border border-white/15 text-white">
        <div className="flex items-center gap-2">
          <span className="font-mono text-xs font-bold text-[#38BDF8]">{airport.iata}</span>
          <span className="text-xs font-semibold">{airport.city} · 3D Airfield</span>
        </div>
        <p className="text-[10px] text-white/65 mt-0.5">
          {airport.runwaysLabel} · Tap any jet for exact size &amp; engine specs
        </p>

        {inspected && (
          <div className="mt-2 pt-2 border-t border-white/15 flex items-start justify-between gap-2">
            <div className="min-w-0">
              <div className="flex items-center gap-1.5">
                <span className="text-[11px] font-bold text-[#FDE68A] truncate">{inspected.title}</span>
                {inspected.parked && (
                  <span className="text-[9px] font-mono uppercase px-1.5 py-0.5 rounded bg-white/10 text-white/75">
                    Gate
                  </span>
                )}
              </div>
              <p className="font-mono text-[10px] text-white/80 mt-0.5">
                {formatSpecSummary(inspected.spec)}
              </p>
              <p className="text-[9.5px] text-white/55">
                Tail: {inspected.spec.tailType} ({inspected.spec.tailHeightM.toFixed(1)}m) · Wing: {inspected.spec.wingMount} ({inspected.spec.wingletStyle})
              </p>
            </div>
            <button
              type="button"
              onClick={() => setInspected(null)}
              className="p-0.5 rounded text-white/50 hover:text-white"
              aria-label="Clear selected aircraft specs"
            >
              <X className="w-3.5 h-3.5" />
            </button>
          </div>
        )}
      </div>

      {/* Collapsible Bottom Center Camera Dock */}
      <div className="absolute bottom-4 left-1/2 -translate-x-1/2 z-10 flex flex-col items-center gap-1.5 max-w-[94vw]">
        <button
          type="button"
          onClick={() => setDockOpen((v) => !v)}
          className="inline-flex items-center gap-1 px-3 py-1 rounded-full bg-[#07132A]/92 border border-white/15 text-[10.5px] font-semibold text-white/85 hover:text-white hover:border-[#38BDF8]/50 transition-colors"
        >
          {dockOpen ? <ChevronDown className="w-3.5 h-3.5" /> : <ChevronUp className="w-3.5 h-3.5" />}
          <span>{dockOpen ? 'Hide Camera Views' : 'Camera Views'}</span>
        </button>

        {dockOpen && (
          <div className="flex items-center gap-1.5 p-1.5 rounded-2xl bg-[#07132A]/92 border border-white/15 shadow-lg overflow-x-auto max-w-full">
            {CAMERA_PRESETS.map((preset) => {
              const active = activePreset === preset.id;
              const Icon =
                preset.id === 'gates'
                  ? Plane
                  : preset.id === 'tower'
                    ? TowerControl
                    : preset.id === 'approach'
                      ? Eye
                      : preset.id === 'top'
                        ? Layers
                        : Compass;
              return (
                <button
                  key={preset.id}
                  type="button"
                  onClick={() => handlePresetClick(preset)}
                  className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-[11px] font-semibold whitespace-nowrap transition-colors ${
                    active
                      ? 'bg-[#1F5BFF] text-white'
                      : 'text-white/75 hover:bg-white/10 hover:text-white'
                  }`}
                >
                  <Icon className="w-3.5 h-3.5" />
                  <span>{preset.label}</span>
                </button>
              );
            })}
          </div>
        )}
      </div>

      {webglError && (
        <div className="absolute inset-0 flex items-center justify-center p-6 text-center text-sm text-white/80 bg-[#07132A]">
          {webglError}
        </div>
      )}
    </div>
  );
}
