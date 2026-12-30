import { useEffect, useRef, useState } from 'react';
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { RotateCcw, X } from 'lucide-react';
import { formatSpecSummary, resolveAircraftSpec, type AircraftSpec } from '../lib/aircraftSpecs';
import { classifyAircraft } from '../lib/aircraftTypes';
import { createDetailedAircraft, type LiverySpec } from './airport3d/aircraftBuilder';

const FLEET_SHOWCASE: Array<{ code: string; short: string; livery: LiverySpec }> = [
  {
    code: 'A359',
    short: 'A350-900',
    livery: {
      name: 'A350 XWB',
      typeCode: 'A359',
      fuselage: '#F8FAFC',
      stripe: '#1E3A8A',
      tail: '#1D3382',
      belly: '#E2E8F0',
      engine: '#F1F5F9',
      engineCollar: '#1D4ED8',
    },
  },
  {
    code: 'B77W',
    short: '777-300ER',
    livery: {
      name: 'Boeing 777-300ER',
      typeCode: 'B77W',
      fuselage: '#F8FAFC',
      stripe: '#475569',
      tail: '#CBD5E1',
      belly: '#E2E8F0',
      engine: '#F1F5F9',
    },
  },
  {
    code: 'B748',
    short: '747-8',
    livery: {
      name: 'Boeing 747-8',
      typeCode: 'B748',
      fuselage: '#F8FAFC',
      upperFuselage: '#0EA5E9',
      stripe: '#0B2D6E',
      tail: '#F8FAFC',
      belly: '#E2E8F0',
      engine: '#F1F5F9',
      engineCollar: '#0EA5E9',
    },
  },
  {
    code: 'A21N',
    short: 'A321neo',
    livery: {
      name: 'Airbus A321neo',
      typeCode: 'A21N',
      fuselage: '#E5E7EB',
      stripe: '#4B5563',
      tail: '#D1D5DB',
      belly: '#D1D5DB',
      engine: '#E5E7EB',
    },
  },
  {
    code: 'A388',
    short: 'A380-800',
    livery: {
      name: 'Airbus A380-800',
      typeCode: 'A388',
      fuselage: '#F8FAFC',
      stripe: '#1E3A8A',
      tail: '#0B1F65',
      belly: '#E2E8F0',
      engine: '#F8FAFC',
    },
  },
  {
    code: 'A35K',
    short: 'A350-1000',
    livery: {
      name: 'A350-1000',
      typeCode: 'A35K',
      fuselage: '#F8FAFC',
      stripe: '#1E3A8A',
      tail: '#1D3382',
      belly: '#E2E8F0',
      engine: '#F1F5F9',
      engineCollar: '#1D4ED8',
    },
  },
  {
    code: 'B744',
    short: '747-400',
    livery: {
      name: 'Boeing 747-400',
      typeCode: 'B744',
      fuselage: '#F8FAFC',
      upperFuselage: '#0EA5E9',
      stripe: '#0B2D6E',
      tail: '#F8FAFC',
      belly: '#E2E8F0',
      engine: '#F1F5F9',
    },
  },
  {
    code: 'B789',
    short: '787-9',
    livery: {
      name: 'Dreamliner',
      typeCode: 'B789',
      fuselage: '#F8FAFC',
      stripe: '#0284C7',
      tail: '#0C4A6E',
      belly: '#E2E8F0',
      engine: '#F1F5F9',
    },
  },
  {
    code: 'A339',
    short: 'A330neo',
    livery: {
      name: 'A330neo',
      typeCode: 'A339',
      fuselage: '#F8FAFC',
      stripe: '#0F172A',
      tail: '#1E293B',
      belly: '#E5E7EB',
      engine: '#E2E8F0',
    },
  },
  {
    code: 'B38M',
    short: '737 MAX 8',
    livery: {
      name: '737 MAX',
      typeCode: 'B38M',
      fuselage: '#F8FAFC',
      stripe: '#1D4ED8',
      tail: '#1E3A8A',
      belly: '#CBD5E1',
      engine: '#E2E8F0',
    },
  },
  {
    code: 'MD11',
    short: 'MD-11',
    livery: {
      name: 'Trijet',
      typeCode: 'MD11',
      fuselage: '#F8FAFC',
      stripe: '#6B7280',
      tail: '#374151',
      belly: '#D1D5DB',
      engine: '#E5E7EB',
    },
  },
  {
    code: 'CRJ9',
    short: 'CRJ-900',
    livery: {
      name: 'Regional T-Tail',
      typeCode: 'CRJ9',
      fuselage: '#F8FAFC',
      stripe: '#334155',
      tail: '#475569',
      belly: '#E2E8F0',
      engine: '#CBD5E1',
    },
  },
  {
    code: 'E190',
    short: 'E190',
    livery: {
      name: 'Embraer',
      typeCode: 'E190',
      fuselage: '#F8FAFC',
      stripe: '#1E40AF',
      tail: '#1E293B',
      belly: '#E5E7EB',
      engine: '#D1D5DB',
    },
  },
  {
    code: 'AT76',
    short: 'ATR 72-600',
    livery: {
      name: 'Turboprop',
      typeCode: 'AT76',
      fuselage: '#F8FAFC',
      stripe: '#4B5563',
      tail: '#1F2937',
      belly: '#E5E7EB',
      engine: '#D1D5DB',
    },
  },
  {
    code: 'C17',
    short: 'C-17',
    livery: {
      name: 'Military Airlift',
      typeCode: 'C17',
      fuselage: '#6B7280',
      stripe: '#4B5563',
      tail: '#374151',
      belly: '#6B7280',
      engine: '#4B5563',
    },
  },
  {
    code: 'F35',
    short: 'F-35',
    livery: {
      name: 'Stealth Fighter',
      typeCode: 'F35',
      fuselage: '#4B5563',
      stripe: '#374151',
      tail: '#1F2937',
      belly: '#4B5563',
      engine: '#374151',
    },
  },
  {
    code: 'C172',
    short: 'Cessna 172',
    livery: {
      name: 'General Aviation',
      typeCode: 'C172',
      fuselage: '#F8FAFC',
      stripe: '#991B1B',
      tail: '#7F1D1D',
      belly: '#E5E7EB',
      engine: '#D1D5DB',
    },
  },
  {
    code: 'H145',
    short: 'H145 Heli',
    livery: {
      name: 'Rotorcraft',
      typeCode: 'H145',
      fuselage: '#E5E7EB',
      stripe: '#B45309',
      tail: '#374151',
      belly: '#9CA3AF',
      engine: '#374151',
    },
  },
];

type DisplayMode = 'stand' | 'gear' | 'flight';
type CameraAngle = 'hero' | 'side' | 'top' | 'front' | 'under';

/** Builds a sleek museum desktop model display stand matching the user's reference photos */
function buildDisplayStand(isSilverStand: boolean, attachY: number): THREE.Group {
  const g = new THREE.Group();

  // Beveled trapezoidal pedestal base (mahogany wood or brushed aluminum)
  const baseShape = new THREE.Shape();
  baseShape.moveTo(-1.05, -0.55);
  baseShape.lineTo(1.05, -0.55);
  baseShape.lineTo(0.85, 0.55);
  baseShape.lineTo(-0.85, 0.55);
  baseShape.closePath();

  const baseGeo = new THREE.ExtrudeGeometry(baseShape, {
    depth: 0.24,
    bevelEnabled: true,
    bevelSegments: 3,
    bevelSize: 0.06,
    bevelThickness: 0.06,
  });
  baseGeo.rotateX(Math.PI / 2);
  baseGeo.rotateY(Math.PI / 2);

  const baseMat = isSilverStand
    ? new THREE.MeshPhysicalMaterial({ color: '#CBD5E1', metalness: 0.48, roughness: 0.32, clearcoat: 0.4 })
    : new THREE.MeshPhysicalMaterial({ color: '#4B1218', metalness: 0.14, roughness: 0.22, clearcoat: 0.85 });

  const base = new THREE.Mesh(baseGeo, baseMat);
  base.position.set(0, 0.3, 0.35);
  g.add(base);

  // Swept curved brushed-aluminum arm rising cleanly to belly socket
  const armCurve = new THREE.CatmullRomCurve3([
    new THREE.Vector3(0, 0.28, 0.85),
    new THREE.Vector3(0, attachY * 0.46, 0.52),
    new THREE.Vector3(0, attachY * 0.82, 0.16),
    new THREE.Vector3(0, attachY, -0.05),
  ]);
  const armGeo = new THREE.TubeGeometry(armCurve, 22, 0.075, 10, false);
  const armMat = new THREE.MeshPhysicalMaterial({
    color: '#D4DBE3',
    metalness: 0.86,
    roughness: 0.22,
    clearcoat: 0.5,
  });
  const arm = new THREE.Mesh(armGeo, armMat);
  arm.scale.set(0.55, 1, 1.35);
  g.add(arm);

  // Small top cradle socket collar
  const socket = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.1, 0.14, 14), armMat);
  socket.position.set(0, attachY - 0.02, -0.05);
  g.add(socket);

  return g;
}

interface AircraftModelInspectorProps {
  initialTypeCode?: string | null;
  onClose: () => void;
}

export function AircraftModelInspector({ initialTypeCode, onClose }: AircraftModelInspectorProps) {
  const initialClean = (initialTypeCode ?? 'A359').trim().toUpperCase();
  const [selectedCode, setSelectedCode] = useState<string>(initialClean || 'A359');
  const [displayMode, setDisplayMode] = useState<DisplayMode>('stand');
  const [autoRotate, setAutoRotate] = useState(true);
  const [activeAngle, setActiveAngle] = useState<CameraAngle>('hero');
  const mountRef = useRef<HTMLDivElement | null>(null);
  const controlsRef = useRef<OrbitControls | null>(null);
  const cameraRef = useRef<THREE.PerspectiveCamera | null>(null);
  const targetRef = useRef<THREE.Vector3>(new THREE.Vector3(0, 1.6, 0));

  const spec: AircraftSpec = resolveAircraftSpec(selectedCode, classifyAircraft({ typeCode: selectedCode }));
  const presetMatch = FLEET_SHOWCASE.find((f) => f.code === spec.typeCode);
  const livery: LiverySpec = presetMatch?.livery ?? {
    name: spec.label,
    typeCode: spec.typeCode,
    fuselage: '#F8FAFC',
    stripe: '#1E293B',
    tail: '#334155',
    belly: '#E2E8F0',
    engine: '#D1D5DB',
  };

  useEffect(() => {
    const container = mountRef.current;
    if (!container) return;

    const isSoftwareGl = (() => {
      const gl = document.createElement('canvas').getContext('webgl2');
      if (!gl) return true;
      const ext = gl.getExtension('WEBGL_debug_renderer_info');
      const gpu = String(gl.getParameter(ext ? ext.UNMASKED_RENDERER_WEBGL : gl.RENDERER));
      gl.getExtension('WEBGL_lose_context')?.loseContext();
      return /SwiftShader|llvmpipe|softpipe|Software|Basic Render/i.test(gpu);
    })();

    const scene = new THREE.Scene();
    scene.background = new THREE.Color('#272B33');
    scene.fog = new THREE.Fog('#272B33', 24, 58);

    const w = Math.max(300, container.clientWidth);
    const h = Math.max(260, container.clientHeight);
    const camera = new THREE.PerspectiveCamera(34, w / h, 0.08, 120);
    cameraRef.current = camera;

    const renderer = new THREE.WebGLRenderer({ antialias: !isSoftwareGl, powerPreference: 'high-performance' });
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.setPixelRatio(isSoftwareGl ? 1 : Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(w, h);
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.18;
    container.appendChild(renderer.domElement);

    const pmrem = new THREE.PMREMGenerator(renderer);
    const envTex = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
    scene.environment = envTex;

    const controls = new OrbitControls(camera, renderer.domElement);
    controls.enableDamping = !isSoftwareGl;
    controls.dampingFactor = 0.08;
    controls.minDistance = 2.6;
    controls.maxDistance = 24;
    controls.autoRotate = !isSoftwareGl && autoRotate;
    controls.autoRotateSpeed = 1.1;
    // Allow orbiting underneath to inspect A321neo flap tracks & gear bay doors!
    controls.maxPolarAngle = Math.PI * 0.92;
    controlsRef.current = controls;

    // 3-point neutral studio lighting rig
    scene.add(new THREE.HemisphereLight('#F8FAFC', '#374151', 1.15));
    const key = new THREE.DirectionalLight('#FFFBF2', 2.35);
    key.position.set(-9, 13, -10);
    scene.add(key);
    const rim = new THREE.DirectionalLight('#CBD5E1', 1.25);
    rim.position.set(10, 7, 11);
    scene.add(rim);
    const bellyFill = new THREE.DirectionalLight('#E2E8F0', 0.72);
    bellyFill.position.set(0, -10, -4);
    scene.add(bellyFill);

    // Subtle matte studio turntable
    const disc = new THREE.Mesh(
      new THREE.CylinderGeometry(8.2, 8.5, 0.12, 64),
      new THREE.MeshStandardMaterial({ color: '#313640', roughness: 0.84, metalness: 0.12 })
    );
    disc.position.y = -0.06;
    scene.add(disc);
    const grid = new THREE.GridHelper(16, 16, '#6B7280', '#4B5563');
    grid.position.y = 0.008;
    scene.add(grid);

    // Normalize aircraft size so A380 to C172 all fill the close-up frame cleanly
    const targetSpan = 8.4;
    const maxDim = Math.max(spec.lengthM, spec.wingspanM);
    const baseUnits = maxDim * 0.048;
    const unitScale = targetSpan / Math.max(0.5, baseUnits);

    const showGear = displayMode !== 'flight';
    const model = createDetailedAircraft(spec, '#F8FAFC', false, {
      livery,
      showGear,
      castShadow: false,
      unitScale,
    });

    if (displayMode === 'stand') {
      const standLift = 2.05;
      model.position.y = standLift;
      // Graceful museum takeoff pitch (nose up +7.5° like SAS A350, KLM 747, Airbus A380 display stands!)
      model.rotation.x = 0.13;
      scene.add(model);
      const isSilver = spec.typeCode === 'A388' || spec.typeCode === 'B77W' || spec.typeCode === 'A21N';
      scene.add(buildDisplayStand(isSilver, standLift + 0.34));
    } else {
      scene.add(model);
    }

    const box = new THREE.Box3().setFromObject(model);
    const center = box.getCenter(new THREE.Vector3());
    targetRef.current.copy(center);
    controls.target.copy(center);
    camera.position.set(center.x - 6.8, center.y + 1.85, center.z - 8.2);
    controls.update();

    let rafId = 0;
    const animate = () => {
      rafId = requestAnimationFrame(animate);
      controls.update();
      renderer.render(scene, camera);
    };
    if (!isSoftwareGl) {
      renderer.compile(scene, camera);
      animate();
    } else {
      renderer.render(scene, camera);
    }

    const ro = new ResizeObserver(() => {
      const nw = Math.max(200, container.clientWidth);
      const nh = Math.max(200, container.clientHeight);
      camera.aspect = nw / nh;
      camera.updateProjectionMatrix();
      renderer.setSize(nw, nh);
      if (isSoftwareGl) renderer.render(scene, camera);
    });
    ro.observe(container);

    return () => {
      cancelAnimationFrame(rafId);
      ro.disconnect();
      controls.dispose();
      renderer.dispose();
      envTex.dispose();
      pmrem.dispose();
      if (renderer.domElement.parentNode === container) {
        container.removeChild(renderer.domElement);
      }
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [spec.typeCode, displayMode]);

  useEffect(() => {
    if (controlsRef.current) {
      controlsRef.current.autoRotate = autoRotate;
    }
  }, [autoRotate]);

  const setCameraPreset = (angle: CameraAngle) => {
    setActiveAngle(angle);
    if (!cameraRef.current || !controlsRef.current) return;
    const c = targetRef.current;
    setAutoRotate(false);
    controlsRef.current.autoRotate = false;
    if (angle === 'hero') cameraRef.current.position.set(c.x - 6.8, c.y + 1.85, c.z - 8.2);
    else if (angle === 'side') cameraRef.current.position.set(c.x + 11.2, c.y + 0.3, c.z);
    else if (angle === 'top') cameraRef.current.position.set(c.x, c.y + 12.2, c.z + 0.1);
    else if (angle === 'front') cameraRef.current.position.set(c.x, c.y + 0.2, c.z - 10.6);
    else if (angle === 'under') cameraRef.current.position.set(c.x - 3.6, c.y - 5.4, c.z - 7.8);
    controlsRef.current.target.copy(c);
    controlsRef.current.update();
  };

  return (
    <div
      className="fixed inset-0 z-50 bg-black/80 flex items-center justify-center p-3 md:p-6"
      role="dialog"
      aria-modal="true"
      aria-label="3D Aircraft Model Inspector"
    >
      <div className="bg-[#23272E] border border-white/15 rounded-3xl w-full max-w-5xl h-[86vh] flex flex-col overflow-hidden shadow-2xl text-white">
        {/* Header */}
        <header className="px-5 py-3.5 border-b border-white/10 flex flex-wrap items-center justify-between gap-2.5">
          <div className="min-w-0">
            <div className="flex items-center gap-2">
              <span className="font-mono text-xs font-bold px-2 py-0.5 rounded bg-[#E5E7EB] text-[#111827]">
                {spec.typeCode}
              </span>
              <h2 className="font-display text-base md:text-lg font-bold truncate">{spec.label}</h2>
            </div>
            <p className="text-[11px] font-mono text-[#CBD5E1] mt-0.5">{formatSpecSummary(spec)}</p>
          </div>
          <div className="flex items-center gap-1.5 shrink-0 flex-wrap">
            {(
              [
                ['stand', 'On Stand'],
                ['gear', 'Gear Down'],
                ['flight', 'In-Flight'],
              ] as const
            ).map(([m, label]) => (
              <button
                key={m}
                type="button"
                onClick={() => setDisplayMode(m)}
                className={`px-2.5 py-1.5 rounded-full text-[11px] font-semibold border transition-colors ${
                  displayMode === m
                    ? 'bg-[#E5E7EB] text-[#111827] border-white'
                    : 'bg-[#374151] text-[#E5E7EB] border-[#6B7280] hover:bg-[#4B5563]'
                }`}
              >
                {label}
              </button>
            ))}
            <button
              type="button"
              onClick={() => setAutoRotate((v) => !v)}
              className={`px-2.5 py-1.5 rounded-full text-[11px] font-semibold border transition-colors ${
                autoRotate
                  ? 'bg-[#E5E7EB] text-[#111827] border-white'
                  : 'bg-[#374151] text-[#E5E7EB] border-[#6B7280]'
              }`}
            >
              {autoRotate ? 'Spin' : 'Paused'}
            </button>
            <button
              type="button"
              onClick={() => setCameraPreset('hero')}
              className="p-2 rounded-full bg-[#374151] hover:bg-[#4B5563] text-white"
              title="Reset view"
            >
              <RotateCcw className="w-4 h-4" />
            </button>
            <button
              type="button"
              onClick={onClose}
              className="p-2 rounded-full bg-[#374151] hover:bg-[#4B5563] text-white"
              aria-label="Close aircraft inspector"
            >
              <X className="w-4 h-4" />
            </button>
          </div>
        </header>

        {/* Close-up 3D viewport */}
        <div className="relative flex-1 min-h-[260px]">
          <div ref={mountRef} className="w-full h-full" />

          {/* Camera angle quick pills (matching blueprint & underside views) */}
          <div className="absolute top-3 left-3 flex flex-wrap gap-1">
            {(
              [
                ['hero', '3/4'],
                ['side', 'Side'],
                ['top', 'Top'],
                ['front', 'Front'],
                ['under', 'Belly'],
              ] as const
            ).map(([angle, label]) => (
              <button
                key={angle}
                type="button"
                onClick={() => setCameraPreset(angle)}
                className={`px-2.5 py-1 rounded-full text-[10px] font-mono font-bold border transition-colors ${
                  activeAngle === angle
                    ? 'bg-[#E5E7EB] text-[#111827] border-white'
                    : 'bg-[#1F242B]/90 text-[#E5E7EB] border-white/20 hover:bg-[#374151]'
                }`}
              >
                {label}
              </button>
            ))}
          </div>

          {/* Signature Structural Feature Badges */}
          <div className="absolute bottom-3 left-3 flex flex-wrap gap-1.5 pointer-events-none">
            {spec.cockpitMask && (
              <span className="px-2.5 py-1 rounded-full bg-[#111827]/85 border border-white/20 text-[10px] font-mono text-white">
                Bandit Cockpit Mask
              </span>
            )}
            {spec.upperDeck === 'a380-full' && (
              <span className="px-2.5 py-1 rounded-full bg-[#111827]/85 border border-white/20 text-[10px] font-mono text-white">
                Full Double Deck · Wingtip Fences
              </span>
            )}
            {spec.upperDeck === 'b747-hump' && (
              <span className="px-2.5 py-1 rounded-full bg-[#111827]/85 border border-white/20 text-[10px] font-mono text-white">
                Sculpted Upper Deck Hump
              </span>
            )}
            {spec.typeCode.startsWith('B77') && (
              <span className="px-2.5 py-1 rounded-full bg-[#111827]/85 border border-white/20 text-[10px] font-mono text-white">
                Chisel APU Tail · Triple Bogie
              </span>
            )}
            {spec.chevrons && (
              <span className="px-2.5 py-1 rounded-full bg-[#111827]/85 border border-white/20 text-[10px] font-mono text-white">
                Serrated Chevrons
              </span>
            )}
            <span className="px-2.5 py-1 rounded-full bg-[#111827]/85 border border-white/20 text-[10px] font-mono text-[#E5E7EB]">
              Airfoil · {spec.flapTrackFairings}× Flap Tracks · {spec.wingSweepDeg}° Sweep
            </span>
          </div>
          <p className="absolute top-3 right-3 text-[10px] font-mono text-[#CBD5E1] bg-[#111827]/75 px-2.5 py-1 rounded-full pointer-events-none">
            Drag to orbit · Scroll to zoom
          </p>
        </div>

        {/* Fleet Picker Strip */}
        <div className="px-4 py-3 bg-[#1E2228] border-t border-white/10 overflow-x-auto flex items-center gap-1.5">
          {FLEET_SHOWCASE.map((item) => {
            const active = item.code === spec.typeCode;
            return (
              <button
                key={item.code}
                type="button"
                onClick={() => setSelectedCode(item.code)}
                className={`px-3 py-1.5 rounded-full text-[11px] font-semibold whitespace-nowrap border transition-colors ${
                  active
                    ? 'bg-[#E5E7EB] text-[#111827] border-white'
                    : 'bg-[#374151] text-[#E5E7EB] border-[#6B7280] hover:bg-[#4B5563]'
                }`}
              >
                {item.short}
              </button>
            );
          })}
        </div>
      </div>
    </div>
  );
}
