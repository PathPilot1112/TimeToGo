import { useEffect, useRef, useState } from 'react';
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import type { TopAirport3D } from '../data/topAirports3d';
import type { AircraftCategory } from '../lib/aircraftTypes';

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

interface SceneContext {
  scene: THREE.Scene;
  camera: THREE.PerspectiveCamera;
  renderer: THREE.WebGLRenderer;
  controls: OrbitControls;
  airportGroup: THREE.Group;
  dynamicGroup: THREE.Group;
  rafId: number;
  dispose: () => void;
}

function disposeObject(obj: THREE.Object3D) {
  obj.traverse((child) => {
    const mesh = child as THREE.Mesh;
    if (mesh.geometry) mesh.geometry.dispose();
    const material = (mesh as unknown as { material?: THREE.Material | THREE.Material[] }).material;
    if (Array.isArray(material)) {
      material.forEach((m) => {
        const map = (m as THREE.MeshStandardMaterial).map;
        if (map) map.dispose();
        m.dispose();
      });
    } else if (material) {
      const map = (material as THREE.MeshStandardMaterial).map;
      if (map) map.dispose();
      material.dispose();
    }
  });
}

function makeLabelSprite(text: string, color = '#E2F2FF', scale = 1): THREE.Sprite {
  const canvas = document.createElement('canvas');
  canvas.width = 512;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (ctx) {
    ctx.clearRect(0, 0, 512, 128);
    ctx.font = 'bold 52px "DM Sans", Arial, sans-serif';
    const width = Math.min(496, ctx.measureText(text).width + 48);
    ctx.fillStyle = 'rgba(6, 17, 42, 0.82)';
    const x0 = (512 - width) / 2;
    ctx.beginPath();
    ctx.roundRect(x0, 22, width, 84, 28);
    ctx.fill();
    ctx.strokeStyle = 'rgba(148, 197, 255, 0.4)';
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

/** Builds a parametric 3D aircraft model. Nose points along -Z. */
function createAircraftModel(
  category: AircraftCategory,
  color: string,
  selected: boolean
): THREE.Group {
  const group = new THREE.Group();
  const bodyMat = new THREE.MeshStandardMaterial({
    color,
    metalness: 0.4,
    roughness: 0.35,
    emissive: selected ? new THREE.Color('#F59E0B') : new THREE.Color('#000000'),
    emissiveIntensity: selected ? 0.35 : 0,
  });
  const darkMat = new THREE.MeshStandardMaterial({
    color: selected ? '#F59E0B' : '#0B1F4D',
    metalness: 0.5,
    roughness: 0.4,
  });
  const glassMat = new THREE.MeshStandardMaterial({
    color: '#BAE6FD',
    metalness: 0.1,
    roughness: 0.1,
    emissive: '#38BDF8',
    emissiveIntensity: 0.25,
  });

  if (category === 'heli') {
    const cabin = new THREE.Mesh(new THREE.SphereGeometry(0.34, 14, 10), bodyMat);
    cabin.scale.set(1, 0.9, 1.35);
    cabin.position.set(0, 0.34, 0);
    group.add(cabin);
    const glass = new THREE.Mesh(new THREE.SphereGeometry(0.26, 12, 8), glassMat);
    glass.position.set(0, 0.38, -0.28);
    glass.scale.set(1, 0.75, 0.7);
    group.add(glass);
    const boom = new THREE.Mesh(new THREE.CylinderGeometry(0.055, 0.09, 1.5, 8), bodyMat);
    boom.rotation.x = Math.PI / 2;
    boom.position.set(0, 0.36, 1.05);
    group.add(boom);
    const fin = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.34, 0.24), darkMat);
    fin.position.set(0, 0.58, 1.7);
    group.add(fin);
    for (const rot of [0, Math.PI / 2]) {
      const blade = new THREE.Mesh(new THREE.BoxGeometry(2.4, 0.025, 0.13), darkMat);
      blade.position.set(0, 0.78, 0);
      blade.rotation.y = rot;
      group.add(blade);
    }
    const mast = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.045, 0.16, 6), darkMat);
    mast.position.set(0, 0.7, 0);
    group.add(mast);
    for (const side of [-1, 1]) {
      const skid = new THREE.Mesh(new THREE.BoxGeometry(0.04, 0.04, 1.15), darkMat);
      skid.position.set(side * 0.24, 0.03, 0);
      group.add(skid);
      const strut = new THREE.Mesh(new THREE.BoxGeometry(0.035, 0.26, 0.035), darkMat);
      strut.position.set(side * 0.2, 0.15, -0.18);
      strut.rotation.z = side * 0.18;
      group.add(strut);
    }
    return group;
  }

  const isJumbo = category === 'a380' || category === 'quadHeavy';
  const isWide = isJumbo || category === 'wideTwin';
  const isMilitary = category === 'military';
  const isSmall = category === 'small';

  const fuselageLen = category === 'a380' ? 2.3 : isJumbo ? 2.1 : isWide ? 1.85 : isMilitary ? 1.55 : isSmall ? 0.95 : 1.35;
  const radius = category === 'a380' ? 0.26 : isJumbo ? 0.23 : isWide ? 0.2 : isMilitary ? 0.12 : isSmall ? 0.085 : 0.135;
  const span = category === 'a380' ? 2.25 : isJumbo ? 2.05 : isWide ? 1.9 : isMilitary ? 1.25 : isSmall ? 1.15 : 1.42;
  const bodyY = radius + 0.22;

  // Fuselage (axis rotated from Y to Z)
  const fuselage = new THREE.Mesh(
    new THREE.CylinderGeometry(radius * 0.82, radius, fuselageLen, 14, 1, false),
    bodyMat
  );
  fuselage.rotation.x = Math.PI / 2;
  fuselage.position.set(0, bodyY, 0);
  group.add(fuselage);

  // Nose cone
  const nose = new THREE.Mesh(new THREE.ConeGeometry(radius * 0.84, radius * 2.2, 14), bodyMat);
  nose.rotation.x = -Math.PI / 2;
  nose.position.set(0, bodyY, -(fuselageLen / 2 + radius * 1.05));
  group.add(nose);

  // Cockpit glass band
  const cockpit = new THREE.Mesh(new THREE.SphereGeometry(radius * 0.9, 12, 8), glassMat);
  cockpit.scale.set(0.85, 0.45, 1.1);
  cockpit.position.set(0, bodyY + radius * 0.45, -(fuselageLen / 2 - radius * 0.4));
  group.add(cockpit);

  // Upper deck hump for the 747 / A380
  if (category === 'quadHeavy' || category === 'a380') {
    const hump = new THREE.Mesh(new THREE.CylinderGeometry(radius * 0.72, radius * 0.84, fuselageLen * 0.42, 12), bodyMat);
    hump.rotation.x = Math.PI / 2;
    hump.scale.y = 0.7;
    hump.position.set(0, bodyY + radius * 0.72, -(fuselageLen * 0.22));
    group.add(hump);
  }

  // Wings
  if (isMilitary) {
    const delta = new THREE.Mesh(new THREE.ConeGeometry(span * 0.62, 1.15, 3), bodyMat);
    delta.rotation.x = Math.PI / 2;
    delta.rotation.z = Math.PI;
    delta.scale.set(1, 1, 0.09);
    delta.position.set(0, bodyY - 0.03, 0.08);
    group.add(delta);
  } else {
    const wing = new THREE.Mesh(new THREE.BoxGeometry(span, 0.055, fuselageLen * 0.34), bodyMat);
    wing.position.set(0, bodyY - 0.02, 0.06);
    group.add(wing);

    // Winglets
    for (const side of [-1, 1]) {
      const winglet = new THREE.Mesh(new THREE.BoxGeometry(0.045, 0.3, 0.28), darkMat);
      winglet.position.set(side * (span / 2), bodyY + 0.13, 0.18);
      winglet.rotation.z = side * -0.28;
      group.add(winglet);
    }
  }

  // Engines
  const enginePositions: number[] =
    category === 'quadHeavy' || category === 'a380'
      ? [-0.36, -0.2, 0.2, 0.36]
      : isSmall
        ? []
        : [-0.28, 0.28];
  for (const rel of enginePositions) {
    const engine = new THREE.Mesh(
      new THREE.CylinderGeometry(radius * 0.42, radius * 0.36, fuselageLen * 0.24, 10),
      darkMat
    );
    engine.rotation.x = Math.PI / 2;
    engine.position.set(rel * span, bodyY - radius * 0.55, 0.14);
    group.add(engine);
  }

  if (isSmall) {
    // Single nose propeller
    const prop = new THREE.Mesh(new THREE.BoxGeometry(0.9, 0.04, 0.05), darkMat);
    prop.position.set(0, bodyY, -(fuselageLen / 2 + radius * 2.3));
    group.add(prop);
  }

  // Tail fin
  const fin = new THREE.Mesh(new THREE.BoxGeometry(0.055, radius * 4.2, fuselageLen * 0.28), darkMat);
  fin.position.set(0, bodyY + radius * 2.0, fuselageLen / 2 - 0.05);
  group.add(fin);

  // Horizontal stabilizer
  const stab = new THREE.Mesh(new THREE.BoxGeometry(span * 0.42, 0.045, fuselageLen * 0.18), bodyMat);
  stab.position.set(0, bodyY + 0.05, fuselageLen / 2 + 0.02);
  group.add(stab);

  if (selected) {
    const ring = new THREE.Mesh(
      new THREE.TorusGeometry(1.55, 0.07, 8, 48),
      new THREE.MeshBasicMaterial({ color: '#F59E0B' })
    );
    ring.rotation.x = Math.PI / 2;
    ring.position.set(0, 0.08, 0);
    ring.name = 'selection-ring';
    group.add(ring);
  }

  return group;
}

function buildAirportModel(airport: TopAirport3D): THREE.Group {
  const group = new THREE.Group();
  const grass = new THREE.Mesh(
    new THREE.CircleGeometry(78, 48),
    new THREE.MeshStandardMaterial({ color: '#0F2A1E', roughness: 1 })
  );
  grass.rotation.x = -Math.PI / 2;
  grass.position.y = -0.02;
  group.add(grass);

  // Soil/shoulder ring
  const shoulder = new THREE.Mesh(
    new THREE.RingGeometry(74, 79, 48),
    new THREE.MeshStandardMaterial({ color: '#1E293B', roughness: 1 })
  );
  shoulder.rotation.x = -Math.PI / 2;
  shoulder.position.y = -0.01;
  group.add(shoulder);

  const runwayMat = new THREE.MeshStandardMaterial({ color: '#1F2937', roughness: 0.9 });
  const markingMat = new THREE.MeshBasicMaterial({ color: '#F8FAFC' });
  const edgeMat = new THREE.MeshBasicMaterial({ color: '#38BDF8' });
  const taxiMat = new THREE.MeshStandardMaterial({ color: '#334155', roughness: 0.95 });

  // Apron + terminal area
  const apron = new THREE.Mesh(new THREE.PlaneGeometry(34, 17), taxiMat);
  apron.rotation.x = -Math.PI / 2;
  apron.position.set(0, 0.015, 0.5);
  group.add(apron);

  const terminalMat = new THREE.MeshStandardMaterial({
    color: '#CBD5E1',
    metalness: 0.2,
    roughness: 0.5,
  });
  const glassMat = new THREE.MeshStandardMaterial({
    color: '#1E3A8A',
    metalness: 0.6,
    roughness: 0.15,
    emissive: '#1F5BFF',
    emissiveIntensity: 0.25,
  });
  const terminal = new THREE.Mesh(new THREE.BoxGeometry(23, 3.6, 4.6), terminalMat);
  terminal.position.set(0, 1.8, 6);
  group.add(terminal);
  const terminalGlass = new THREE.Mesh(new THREE.BoxGeometry(22.4, 1.5, 4.8), glassMat);
  terminalGlass.position.set(0, 2.4, 6);
  group.add(terminalGlass);
  const roof = new THREE.Mesh(
    new THREE.BoxGeometry(24, 0.35, 5.4),
    new THREE.MeshStandardMaterial({ color: '#E2E8F0', roughness: 0.6 })
  );
  roof.position.set(0, 3.8, 6);
  group.add(roof);

  // Concourse piers + gates / jet bridges
  for (const side of [-1, 1]) {
    const pier = new THREE.Mesh(new THREE.BoxGeometry(16, 2.4, 2.2), terminalMat);
    pier.position.set(side * 4, 1.2, 3.9);
    group.add(pier);
    const pierGlass = new THREE.Mesh(new THREE.BoxGeometry(15.6, 1, 2.3), glassMat);
    pierGlass.position.set(side * 4, 1.8, 3.9);
    group.add(pierGlass);
    for (let i = 0; i < 5; i++) {
      const bridge = new THREE.Mesh(
        new THREE.BoxGeometry(0.34, 0.34, 2.0),
        new THREE.MeshStandardMaterial({ color: '#94A3B8', roughness: 0.5 })
      );
      bridge.position.set(side * (1.5 + i * 2.6), 1.1, 1.9);
      group.add(bridge);
    }
  }

  // Control tower
  const towerBase = new THREE.Mesh(
    new THREE.CylinderGeometry(0.55, 0.8, 9, 12),
    new THREE.MeshStandardMaterial({ color: '#E2E8F0', roughness: 0.5 })
  );
  towerBase.position.set(12, 4.5, 7.5);
  group.add(towerBase);
  const towerCab = new THREE.Mesh(
    new THREE.CylinderGeometry(1.25, 0.95, 1.7, 12),
    glassMat
  );
  towerCab.position.set(12, 9.6, 7.5);
  group.add(towerCab);
  const towerRoof = new THREE.Mesh(
    new THREE.CylinderGeometry(1.4, 1.4, 0.25, 12),
    new THREE.MeshStandardMaterial({ color: '#F8FAFC' })
  );
  towerRoof.position.set(12, 10.55, 7.5);
  group.add(towerRoof);

  // Runways
  for (const rwy of airport.runways) {
    const lengthU = rwy.lengthM * UNITS_PER_METRE;
    const widthU = 0.62;
    const cx = rwy.xM * UNITS_PER_METRE;
    const cz = -(rwy.zM * UNITS_PER_METRE);
    const headingRad = THREE.MathUtils.degToRad(rwy.headingDeg);

    const rwyGroup = new THREE.Group();
    rwyGroup.position.set(cx, 0.06, cz);
    rwyGroup.rotation.y = -headingRad;

    const strip = new THREE.Mesh(new THREE.BoxGeometry(widthU, 0.14, lengthU), runwayMat);
    rwyGroup.add(strip);

    // Edge lights
    for (const side of [-1, 1]) {
      const edge = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.04, lengthU), edgeMat);
      edge.position.set(side * (widthU / 2 + 0.05), 0.08, 0);
      rwyGroup.add(edge);
    }

    // Centerline dashes
    const dashCount = Math.floor(lengthU / 1.6);
    for (let i = 0; i < dashCount; i++) {
      const dash = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.02, 0.75), markingMat);
      dash.position.set(0, 0.09, -lengthU / 2 + 1.1 + i * 1.6);
      rwyGroup.add(dash);
    }

    // Threshold piano keys at both ends
    for (const end of [-1, 1]) {
      for (let k = -2; k <= 2; k++) {
        const key = new THREE.Mesh(new THREE.BoxGeometry(0.09, 0.02, 1.1), markingMat);
        key.position.set(k * 0.11, 0.09, end * (lengthU / 2 - 0.95));
        rwyGroup.add(key);
      }
    }

    rwyGroup.userData.ident = rwy.ident;
    group.add(rwyGroup);
  }

  // Airport name label floating above terminal
  const label = makeLabelSprite(`${airport.iata} · ${airport.city}`, '#7DD3FC', 1.5);
  label.position.set(0, 13.5, 6);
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
  const onSelectRef = useRef(onSelectFlight);
  onSelectRef.current = onSelectFlight;
  const flightsRef = useRef(flights);
  flightsRef.current = flights;
  const selectedIcaoRef = useRef(selectedIcao);
  selectedIcaoRef.current = selectedIcao;

  // Initialise renderer + airport model. Re-runs when the airport changes.
  useEffect(() => {
    const container = containerRef.current;
    if (!container) return;

    let renderer: THREE.WebGLRenderer;
    try {
      renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    } catch {
      setWebglError('WebGL is not available in this browser. The 3D model cannot be shown.');
      return;
    }
    setWebglError(null);

    const width = Math.max(container.clientWidth, 320);
    const height = Math.max(container.clientHeight, 320);
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(width, height);
    renderer.domElement.style.display = 'block';
    renderer.domElement.style.width = '100%';
    renderer.domElement.style.height = '100%';
    container.appendChild(renderer.domElement);

    const scene = new THREE.Scene();
    scene.background = new THREE.Color('#060F22');
    scene.fog = new THREE.Fog('#060F22', 150, 520);

    const camera = new THREE.PerspectiveCamera(46, width / height, 0.5, 1600);
    camera.position.set(34, 27, 44);

    const hemi = new THREE.HemisphereLight('#BFDBFE', '#0B1F4D', 1.15);
    scene.add(hemi);
    const sun = new THREE.DirectionalLight('#FFFFFF', 1.5);
    sun.position.set(50, 90, 35);
    scene.add(sun);
    const rim = new THREE.DirectionalLight('#38BDF8', 0.7);
    rim.position.set(-60, 30, -50);
    scene.add(rim);

    // Distant ground plane + grid
    const ground = new THREE.Mesh(
      new THREE.PlaneGeometry(1400, 1400),
      new THREE.MeshStandardMaterial({ color: '#081426', roughness: 1 })
    );
    ground.rotation.x = -Math.PI / 2;
    ground.position.y = -0.2;
    scene.add(ground);

    const grid = new THREE.GridHelper(900, 90, '#1E3A8A', '#12264A');
    grid.position.y = -0.18;
    (grid.material as THREE.Material).transparent = true;
    (grid.material as THREE.Material).opacity = 0.35;
    scene.add(grid);

    // Compass north marker
    const northSprite = makeLabelSprite('N ↑', '#93C5FD', 1);
    northSprite.position.set(0, 1.5, -82);
    scene.add(northSprite);

    const airportGroup = buildAirportModel(airport);
    scene.add(airportGroup);

    const dynamicGroup = new THREE.Group();
    scene.add(dynamicGroup);

    const controls = new OrbitControls(camera, renderer.domElement);
    controls.enableDamping = true;
    controls.dampingFactor = 0.08;
    controls.minDistance = 14;
    controls.maxDistance = 900;
    controls.maxPolarAngle = Math.PI / 2 - 0.03;
    controls.target.set(0, 1.5, 2);
    controls.update();

    // Click-to-select aircraft via raycasting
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
      const hits = raycaster.intersectObjects(dynamicGroup.children, true);
      for (const hit of hits) {
        let node: THREE.Object3D | null = hit.object;
        while (node && !node.userData?.icao24 && node.parent && node.parent !== dynamicGroup) {
          node = node.parent;
        }
        if (node?.userData?.icao24) {
          const icao = String(node.userData.icao24);
          if (icao !== selectedIcaoRef.current) onSelectRef.current(icao);
          break;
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

    let rafId = 0;
    const animate = () => {
      rafId = window.requestAnimationFrame(animate);
      const t = performance.now() / 1000;
      const ring = dynamicGroup.getObjectByName('selection-ring');
      if (ring) {
        const s = 1 + Math.sin(t * 3.2) * 0.08;
        ring.scale.setScalar(s);
      }
      controls.update();
      renderer.render(scene, camera);
    };
    animate();

    ctxRef.current = {
      scene,
      camera,
      renderer,
      controls,
      airportGroup,
      dynamicGroup,
      rafId,
      dispose: () => {
        window.cancelAnimationFrame(rafId);
        observer.disconnect();
        renderer.domElement.removeEventListener('pointerdown', onPointerDown);
        renderer.domElement.removeEventListener('pointerup', onPointerUp);
        controls.dispose();
        clearGroup(dynamicGroup);
        clearGroup(airportGroup);
        grid.geometry.dispose();
        (grid.material as THREE.Material).dispose();
        ground.geometry.dispose();
        (ground.material as THREE.Material).dispose();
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

  // Update live aircraft + route arc whenever data changes
  useEffect(() => {
    const ctx = ctxRef.current;
    if (!ctx) return;
    const { dynamicGroup } = ctx;
    clearGroup(dynamicGroup);

    const cosLat = Math.cos(THREE.MathUtils.degToRad(airport.lat));
    const toLocal = (lat: number, lon: number): [number, number] => {
      const x = (lon - airport.lon) * cosLat * UNITS_PER_DEG;
      const z = -(lat - airport.lat) * UNITS_PER_DEG;
      return [x, z];
    };

    for (const fl of flights) {
      const [x, z] = toLocal(fl.lat, fl.lon);
      // Keep the scene readable: aircraft far outside the model are hidden
      if (Math.hypot(x, z) > 620) continue;
      const selected = fl.icao24 === selectedIcao;
      const color = selected ? '#F59E0B' : CATEGORY_COLOR[fl.category];
      const model = createAircraftModel(fl.category, color, selected);
      const altitudeU = fl.onGround
        ? 0
        : Math.min(1, Math.max(0, fl.altM ?? 0) / 12500) * 4.5 + 0.35;
      model.position.set(x, 0.12 + altitudeU, z);
      if (fl.headingDeg !== null && Number.isFinite(fl.headingDeg)) {
        model.rotation.y = -THREE.MathUtils.degToRad(fl.headingDeg);
      }
      const scale = selected ? 1.5 : 1.15;
      model.scale.setScalar(scale);
      if (fl.onGround) model.position.y = 0.12;
      model.userData.icao24 = fl.icao24;

      const labelText = selected
        ? `${fl.callsign} · ${fl.typeCode || fl.category}`
        : fl.callsign;
      const label = makeLabelSprite(
        labelText,
        selected ? '#FDE68A' : '#E2F2FF',
        selected ? 1.25 : 0.8
      );
      label.position.set(0, 2.1 + (fl.onGround ? 0 : altitudeU * 0.25), 0);
      model.add(label);
      dynamicGroup.add(model);
    }

    // Route arc: origin → destination compressed to fit the model, with coordinate labels
    if (
      route?.origin &&
      route.destination &&
      Number.isFinite(route.origin.lat) &&
      Number.isFinite(route.origin.lon) &&
      Number.isFinite(route.destination.lat) &&
      Number.isFinite(route.destination.lon)
    ) {
      const [ox, oz] = [
        (route.origin.lon - airport.lon) * cosLat,
        -(route.origin.lat - airport.lat),
      ];
      const [dx, dz] = [
        (route.destination.lon - airport.lon) * cosLat,
        -(route.destination.lat - airport.lat),
      ];
      const midX = (ox + dx) / 2;
      const midZ = (oz + dz) / 2;
      const extent = Math.max(Math.abs(dx - ox), Math.abs(dz - oz), 0.0001);
      const fit = 32 / extent; // fit route across ±32 units
      const start = new THREE.Vector3((ox - midX) * fit, 0.4, (oz - midZ) * fit);
      const end = new THREE.Vector3((dx - midX) * fit, 0.4, (dz - midZ) * fit);
      const mid = new THREE.Vector3().addVectors(start, end).multiplyScalar(0.5);
      mid.y = 11 + start.distanceTo(end) * 0.16;
      const curve = new THREE.QuadraticBezierCurve3(start, mid, end);
      const points = curve.getPoints(72);
      const arcGeo = new THREE.BufferGeometry().setFromPoints(points);
      const arcMat = new THREE.LineBasicMaterial({ color: '#38BDF8', transparent: true, opacity: 0.95 });
      const arc = new THREE.Line(arcGeo, arcMat);
      dynamicGroup.add(arc);

      // Ground shadow line
      const groundPts = [new THREE.Vector3(start.x, 0.16, start.z), new THREE.Vector3(end.x, 0.16, end.z)];
      const groundLine = new THREE.Line(
        new THREE.BufferGeometry().setFromPoints(groundPts),
        new THREE.LineDashedMaterial({ color: '#1F5BFF', dashSize: 1.2, gapSize: 1.2, transparent: true, opacity: 0.55 })
      );
      groundLine.computeLineDistances();
      dynamicGroup.add(groundLine);

      // Endpoint markers
      const originMarker = new THREE.Mesh(
        new THREE.SphereGeometry(0.9, 18, 12),
        new THREE.MeshStandardMaterial({ color: '#F59E0B', emissive: '#F59E0B', emissiveIntensity: 0.5 })
      );
      originMarker.position.copy(start);
      dynamicGroup.add(originMarker);

      const destMarker = new THREE.Mesh(
        new THREE.SphereGeometry(0.9, 18, 12),
        new THREE.MeshStandardMaterial({ color: '#22D3EE', emissive: '#22D3EE', emissiveIntensity: 0.5 })
      );
      destMarker.position.copy(end);
      dynamicGroup.add(destMarker);

      const originLabel = makeLabelSprite(
        `${route.origin.label} ${route.origin.lat.toFixed(2)}°, ${route.origin.lon.toFixed(2)}°`,
        '#FDE68A',
        1.05
      );
      originLabel.position.set(start.x, start.y + 2.6, start.z);
      dynamicGroup.add(originLabel);

      const destLabel = makeLabelSprite(
        `${route.destination.label} ${route.destination.lat.toFixed(2)}°, ${route.destination.lon.toFixed(2)}°`,
        '#A5F3FC',
        1.05
      );
      destLabel.position.set(end.x, end.y + 2.6, end.z);
      dynamicGroup.add(destLabel);

      // Vertical drop stems for endpoints
      for (const [p, col] of [
        [start, '#F59E0B'],
        [end, '#22D3EE'],
      ] as const) {
        const stem = new THREE.Line(
          new THREE.BufferGeometry().setFromPoints([
            new THREE.Vector3(p.x, 0.16, p.z),
            new THREE.Vector3(p.x, p.y, p.z),
          ]),
          new THREE.LineBasicMaterial({ color: col, transparent: true, opacity: 0.5 })
        );
        dynamicGroup.add(stem);
      }
    }
  }, [airport, flights, selectedIcao, route]);

  return (
    <div className="relative w-full h-full min-h-[360px] bg-[#060F22]">
      <div ref={containerRef} className="absolute inset-0" />
      {webglError && (
        <div className="absolute inset-0 flex items-center justify-center p-6 text-center text-sm text-white/80">
          {webglError}
        </div>
      )}
    </div>
  );
}
