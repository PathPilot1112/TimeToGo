import { useEffect, useRef, useState } from 'react';
import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { RotateCcw, X } from 'lucide-react';
import { formatSpecSummary, resolveAircraftSpec, type AircraftSpec } from '../lib/aircraftSpecs';
import { classifyAircraft } from '../lib/aircraftTypes';
import { createDetailedAircraft, type LiverySpec } from './airport3d/aircraftBuilder';

const FLEET_SHOWCASE: Array<{ code: string; short: string; livery: LiverySpec }> = [
  { code: 'A359', short: 'A350-900', livery: { name: 'Airbus XWB', typeCode: 'A359', fuselage: '#F8FAFC', stripe: '#0F172A', tail: '#1E293B', belly: '#E2E8F0', engine: '#E2E8F0' } },
  { code: 'A35K', short: 'A350-1000', livery: { name: 'A350-1000', typeCode: 'A35K', fuselage: '#F8FAFC', stripe: '#4B5563', tail: '#7F1D1D', belly: '#E5E7EB', engine: '#D1D5DB' } },
  { code: 'A388', short: 'A380-800', livery: { name: 'Superheavy', typeCode: 'A388', fuselage: '#F8FAFC', stripe: '#B45309', tail: '#991B1B', belly: '#E5E7EB', engine: '#F3F4F6' } },
  { code: 'B748', short: '747-8', livery: { name: 'Queen of Skies', typeCode: 'B748', fuselage: '#F8FAFC', stripe: '#1E3A8A', tail: '#0F172A', belly: '#CBD5E1', engine: '#E2E8F0' } },
  { code: 'B77W', short: '777-300ER', livery: { name: 'Triple Seven', typeCode: 'B77W', fuselage: '#F8FAFC', stripe: '#1F2937', tail: '#374151', belly: '#E5E7EB', engine: '#D1D5DB' } },
  { code: 'B789', short: '787-9', livery: { name: 'Dreamliner', typeCode: 'B789', fuselage: '#F8FAFC', stripe: '#0284C7', tail: '#0C4A6E', belly: '#E2E8F0', engine: '#F1F5F9' } },
  { code: 'A339', short: 'A330neo', livery: { name: 'A330neo', typeCode: 'A339', fuselage: '#F8FAFC', stripe: '#0F172A', tail: '#1E293B', belly: '#E5E7EB', engine: '#E2E8F0' } },
  { code: 'A21N', short: 'A321neo', livery: { name: 'A321neo', typeCode: 'A21N', fuselage: '#F8FAFC', stripe: '#111827', tail: '#374151', belly: '#E5E7EB', engine: '#D1D5DB' } },
  { code: 'B38M', short: '737 MAX 8', livery: { name: '737 MAX', typeCode: 'B38M', fuselage: '#F8FAFC', stripe: '#1D4ED8', tail: '#1E3A8A', belly: '#CBD5E1', engine: '#E2E8F0' } },
  { code: 'MD11', short: 'MD-11', livery: { name: 'Trijet', typeCode: 'MD11', fuselage: '#F8FAFC', stripe: '#6B7280', tail: '#374151', belly: '#D1D5DB', engine: '#E5E7EB' } },
  { code: 'CRJ9', short: 'CRJ-900', livery: { name: 'Regional T-Tail', typeCode: 'CRJ9', fuselage: '#F8FAFC', stripe: '#334155', tail: '#475569', belly: '#E2E8F0', engine: '#CBD5E1' } },
  { code: 'E190', short: 'E190', livery: { name: 'Embraer', typeCode: 'E190', fuselage: '#F8FAFC', stripe: '#1E40AF', tail: '#1E293B', belly: '#E5E7EB', engine: '#D1D5DB' } },
  { code: 'AT76', short: 'ATR 72-600', livery: { name: 'Turboprop', typeCode: 'AT76', fuselage: '#F8FAFC', stripe: '#4B5563', tail: '#1F2937', belly: '#E5E7EB', engine: '#D1D5DB' } },
  { code: 'C17', short: 'C-17', livery: { name: 'Military Airlift', typeCode: 'C17', fuselage: '#6B7280', stripe: '#4B5563', tail: '#374151', belly: '#6B7280', engine: '#4B5563' } },
  { code: 'F35', short: 'F-35', livery: { name: 'Stealth Fighter', typeCode: 'F35', fuselage: '#4B5563', stripe: '#374151', tail: '#1F2937', belly: '#4B5563', engine: '#374151' } },
  { code: 'C172', short: 'Cessna 172', livery: { name: 'General Aviation', typeCode: 'C172', fuselage: '#F8FAFC', stripe: '#991B1B', tail: '#7F1D1D', belly: '#E5E7EB', engine: '#D1D5DB' } },
  { code: 'H145', short: 'H145 Heli', livery: { name: 'Rotorcraft', typeCode: 'H145', fuselage: '#E5E7EB', stripe: '#B45309', tail: '#374151', belly: '#9CA3AF', engine: '#374151' } },
];

interface AircraftModelInspectorProps {
  initialTypeCode?: string | null;
  onClose: () => void;
}

export function AircraftModelInspector({ initialTypeCode, onClose }: AircraftModelInspectorProps) {
  const initialClean = (initialTypeCode ?? 'A359').trim().toUpperCase();
  const [selectedCode, setSelectedCode] = useState<string>(initialClean || 'A359');
  const [showGear, setShowGear] = useState(true);
  const [autoRotate, setAutoRotate] = useState(true);
  const mountRef = useRef<HTMLDivElement | null>(null);
  const controlsRef = useRef<OrbitControls | null>(null);
  const cameraRef = useRef<THREE.PerspectiveCamera | null>(null);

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

    const scene = new THREE.Scene();
    scene.background = new THREE.Color('#272B33');
    scene.fog = new THREE.Fog('#272B33', 22, 52);

    const w = Math.max(300, container.clientWidth);
    const h = Math.max(260, container.clientHeight);
    const camera = new THREE.PerspectiveCamera(36, w / h, 0.08, 120);
    camera.position.set(-7.6, 3.3, -8.4);
    cameraRef.current = camera;

    const renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(w, h);
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.15;
    container.appendChild(renderer.domElement);

    const pmrem = new THREE.PMREMGenerator(renderer);
    const envTex = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
    scene.environment = envTex;

    const controls = new OrbitControls(camera, renderer.domElement);
    controls.enableDamping = true;
    controls.dampingFactor = 0.08;
    controls.minDistance = 2.8;
    controls.maxDistance = 20;
    controls.target.set(0, 0.9, 0);
    controls.autoRotate = autoRotate;
    controls.autoRotateSpeed = 1.2;
    controls.maxPolarAngle = Math.PI * 0.49;
    controlsRef.current = controls;

    // Neutral studio lighting
    scene.add(new THREE.HemisphereLight('#F3F4F6', '#374151', 1.1));
    const key = new THREE.DirectionalLight('#FFFFFF', 2.2);
    key.position.set(-8, 12, -9);
    scene.add(key);
    const rim = new THREE.DirectionalLight('#CBD5E1', 1.1);
    rim.position.set(9, 6, 10);
    scene.add(rim);

    // Studio hangar turntable grid
    const disc = new THREE.Mesh(
      new THREE.CylinderGeometry(8.5, 8.8, 0.14, 64),
      new THREE.MeshStandardMaterial({ color: '#323741', roughness: 0.78, metalness: 0.15 })
    );
    disc.position.y = -0.07;
    scene.add(disc);
    const grid = new THREE.GridHelper(17, 17, '#6B7280', '#4B5563');
    grid.position.y = 0.01;
    scene.add(grid);

    // Normalize aircraft so every model (A380 to C172) fills the close-up frame cleanly
    const targetSpan = 8.4;
    const maxDim = Math.max(spec.lengthM, spec.wingspanM);
    const baseUnits = maxDim * 0.048;
    const unitScale = targetSpan / Math.max(0.5, baseUnits);

    const model = createDetailedAircraft(spec, '#F8FAFC', false, {
      livery,
      showGear,
      castShadow: false,
      unitScale,
    });
    scene.add(model);

    // Frame camera vertically on aircraft center
    const box = new THREE.Box3().setFromObject(model);
    const center = box.getCenter(new THREE.Vector3());
    controls.target.copy(center);
    camera.position.set(center.x - 6.8, center.y + 2.4, center.z - 7.6);
    controls.update();

    let rafId = 0;
    const animate = () => {
      rafId = requestAnimationFrame(animate);
      controls.update();
      renderer.render(scene, camera);
    };
    animate();

    const ro = new ResizeObserver(() => {
      const nw = Math.max(200, container.clientWidth);
      const nh = Math.max(200, container.clientHeight);
      camera.aspect = nw / nh;
      camera.updateProjectionMatrix();
      renderer.setSize(nw, nh);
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
  }, [spec.typeCode, showGear]);

  useEffect(() => {
    if (controlsRef.current) {
      controlsRef.current.autoRotate = autoRotate;
    }
  }, [autoRotate]);

  const resetCamera = () => {
    if (cameraRef.current && controlsRef.current) {
      cameraRef.current.position.set(-6.8, 3.0, -7.6);
      controlsRef.current.update();
    }
  };

  return (
    <div
      className="fixed inset-0 z-50 bg-black/75 backdrop-blur-sm flex items-center justify-center p-3 md:p-6"
      role="dialog"
      aria-modal="true"
      aria-label="3D Aircraft Model Inspector"
    >
      <div className="bg-[#23272E] border border-white/15 rounded-3xl w-full max-w-5xl h-[86vh] flex flex-col overflow-hidden shadow-2xl text-white">
        {/* Header */}
        <header className="px-5 py-3.5 border-b border-white/10 flex items-center justify-between gap-3">
          <div className="min-w-0">
            <div className="flex items-center gap-2">
              <span className="font-mono text-xs font-bold px-2 py-0.5 rounded bg-[#E5E7EB] text-[#111827]">
                {spec.typeCode}
              </span>
              <h2 className="font-display text-base md:text-lg font-bold truncate">
                {spec.label}
              </h2>
            </div>
            <p className="text-[11px] font-mono text-[#CBD5E1] mt-0.5">
              {formatSpecSummary(spec)}
            </p>
          </div>
          <div className="flex items-center gap-2 shrink-0">
            <button
              type="button"
              onClick={() => setShowGear((v) => !v)}
              className={`px-3 py-1.5 rounded-full text-[11px] font-semibold border transition-colors ${
                showGear
                  ? 'bg-[#E5E7EB] text-[#111827] border-white'
                  : 'bg-[#374151] text-[#E5E7EB] border-[#6B7280]'
              }`}
            >
              {showGear ? 'Gear Down' : 'In-Flight'}
            </button>
            <button
              type="button"
              onClick={() => setAutoRotate((v) => !v)}
              className={`px-3 py-1.5 rounded-full text-[11px] font-semibold border transition-colors ${
                autoRotate
                  ? 'bg-[#E5E7EB] text-[#111827] border-white'
                  : 'bg-[#374151] text-[#E5E7EB] border-[#6B7280]'
              }`}
            >
              {autoRotate ? 'Spinning' : 'Paused'}
            </button>
            <button
              type="button"
              onClick={resetCamera}
              className="p-2 rounded-full bg-[#374151] hover:bg-[#4B5563] text-white"
              title="Reset zoom"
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

          {/* Signature Feature Badges */}
          <div className="absolute bottom-3 left-3 flex flex-wrap gap-1.5 pointer-events-none">
            {spec.cockpitMask && (
              <span className="px-2.5 py-1 rounded-full bg-black/75 border border-white/20 text-[10px] font-mono text-white">
                Bandit Cockpit Mask
              </span>
            )}
            {spec.upperDeck === 'a380-full' && (
              <span className="px-2.5 py-1 rounded-full bg-black/75 border border-white/20 text-[10px] font-mono text-white">
                Full Double Deck
              </span>
            )}
            {spec.upperDeck === 'b747-hump' && (
              <span className="px-2.5 py-1 rounded-full bg-black/75 border border-white/20 text-[10px] font-mono text-white">
                Upper Deck Hump
              </span>
            )}
            {spec.chevrons && (
              <span className="px-2.5 py-1 rounded-full bg-black/75 border border-white/20 text-[10px] font-mono text-white">
                Serrated Chevrons
              </span>
            )}
            <span className="px-2.5 py-1 rounded-full bg-black/75 border border-white/20 text-[10px] font-mono text-[#E5E7EB]">
              Wingtip: {spec.wingletStyle} · Sweep {spec.wingSweepDeg}°
            </span>
            <span className="px-2.5 py-1 rounded-full bg-black/75 border border-white/20 text-[10px] font-mono text-[#E5E7EB]">
              Tail: {spec.tailType} ({spec.tailHeightM.toFixed(1)}m)
            </span>
          </div>
          <p className="absolute top-3 right-3 text-[10px] font-mono text-[#CBD5E1] bg-black/50 px-2.5 py-1 rounded-full pointer-events-none">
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
