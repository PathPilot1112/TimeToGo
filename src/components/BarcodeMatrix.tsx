import { useMemo } from 'react';

interface BarcodeMatrixProps {
  value: string;
  size?: number;
  className?: string;
}

/** Deterministic SVG matrix representing a boarding pass 2D barcode */
export function BarcodeMatrix({ value, size = 64, className = '' }: BarcodeMatrixProps) {
  const cells = useMemo(() => {
    const grid = 13;
    const out: { x: number; y: number; color: string }[] = [];

    let seed = 2166136261;
    for (let i = 0; i < value.length; i++) {
      seed ^= value.charCodeAt(i);
      seed = Math.imul(seed, 16777619);
    }

    const nextBit = () => {
      seed ^= seed << 13;
      seed ^= seed >>> 17;
      seed ^= seed << 5;
      return (seed >>> 0) % 100 > 44;
    };

    const isFinder = (x: number, y: number) =>
      (x < 4 && y < 4) || (x >= grid - 4 && y < 4) || (x < 4 && y >= grid - 4);

    for (let y = 0; y < grid; y++) {
      for (let x = 0; x < grid; x++) {
        if (isFinder(x, y)) continue;
        if (nextBit()) {
          out.push({
            x,
            y,
            color: (x + y) % 5 === 0 ? '#1F5BFF' : '#0B1F4D',
          });
        }
      }
    }
    return { grid, out };
  }, [value]);

  const cell = 100 / cells.grid;

  const renderFinder = (ox: number, oy: number) => (
    <g key={`${ox}-${oy}`}>
      <rect x={ox * cell} y={oy * cell} width={cell * 3} height={cell * 3} fill="#0B1F4D" rx="1.2" />
      <rect x={(ox + 0.65) * cell} y={(oy + 0.65) * cell} width={cell * 1.7} height={cell * 1.7} fill="#FFFFFF" />
      <rect x={(ox + 1.1) * cell} y={(oy + 1.1) * cell} width={cell * 0.8} height={cell * 0.8} fill="#1F5BFF" />
    </g>
  );

  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 100 100"
      className={className}
      role="img"
      aria-label={`Boarding pass barcode for ${value}`}
    >
      <rect width="100" height="100" fill="#FFFFFF" rx="4" />
      {renderFinder(0.5, 0.5)}
      {renderFinder(cells.grid - 3.5, 0.5)}
      {renderFinder(0.5, cells.grid - 3.5)}
      {cells.out.map((c) => (
        <rect
          key={`${c.x}-${c.y}`}
          x={c.x * cell + 0.4}
          y={c.y * cell + 0.4}
          width={cell - 0.8}
          height={cell - 0.8}
          fill={c.color}
          rx="0.8"
        />
      ))}
    </svg>
  );
}
