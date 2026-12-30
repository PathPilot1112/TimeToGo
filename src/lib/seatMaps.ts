export type SeatMapMode = 'aircraft' | 'fighter' | 'helicopter' | 'cargo' | 'train' | 'cab';

export interface CabinSection {
  name: string;
  blocks: string[][];
  startRow: number;
  endRow: number;
  exitRows?: number[];
  wingRange?: [number, number];
  /** Optional short badge shown inside/under a seat, keyed by column letter (e.g. 'LB', 'MB', 'SL') or `${row}${letter}` (e.g. '1A': 'PLT'). */
  seatBadges?: Record<string, string>;
  /** Optional section note explaining layout (e.g. troop benches, ejection seats, bay cycle). */
  note?: string;
}

export interface CabinDeck {
  name: string;
  sections: CabinSection[];
}

export interface SeatMapSpec {
  label: string;
  family: string;
  approxSeats: number;
  mode?: SeatMapMode;
  note?: string;
  decks: CabinDeck[];
}

export function layoutCode(section: CabinSection): string {
  const modeStr = section.blocks.map((b) => b.length).join('-');
  return modeStr;
}

export function getSeatBadge(section: CabinSection, row: number, letter: string): string | undefined {
  return section.seatBadges?.[`${row}${letter}`] ?? section.seatBadges?.[letter];
}

export function resolveSeatMap(typeCodeOrName?: string | null): SeatMapSpec {
  const raw = (typeCodeOrName ?? '').trim().toUpperCase();
  const hasAny = (keys: string[]) => keys.some((k) => raw === k || raw.includes(k));

  // --- SINGLE-SEAT STEALTH / AIR-SUPERIORITY FIGHTERS ---
  if (hasAny(['F35', 'F-35', 'F22', 'F-22', 'A10', 'A-10', 'MG29', 'MIG29', 'SU27', 'SU35', 'J20'])) {
    const isF35 = hasAny(['F35', 'F-35']);
    const isF22 = hasAny(['F22', 'F-22']);
    return {
      label: isF35 ? 'F-35 Lightning II' : isF22 ? 'F-22 Raptor' : raw || 'Fighter Jet',
      family: 'Single-Seat Fighter Cockpit',
      approxSeats: 1,
      mode: 'fighter',
      note: isF35
        ? 'Strictly single-seat Martin-Baker US16E ejection seat with 20×8 in panoramic touchscreen & HMDS visor.'
        : isF22
          ? 'Single-seat air-superiority cockpit built for sensor fusion, stealth volume, and high-G combat.'
          : 'Single-seat high-G ejection cockpit beneath a frameless bubble canopy. No passenger rows.',
      decks: [
        {
          name: 'Cockpit',
          sections: [
            {
              name: 'Ejection Seat',
              blocks: [['PLT']],
              startRow: 1,
              endRow: 1,
              seatBadges: { '1PLT': '1-SEAT' },
              note: 'Centerline pilot station · side-stick / HOTAS controls',
            },
          ],
        },
      ],
    };
  }

  // --- MULTI-ROLE FIGHTERS (SINGLE & TANDEM TWO-SEAT VARIANTS) ---
  if (
    hasAny([
      'EUFI', 'TYPH', 'EUROFIGHTER', 'RFAL', 'RAFALE',
      'F16', 'F-16', 'F18', 'F-18', 'FA18', 'F15', 'F-15',
      'SU30', 'SU-30', 'T38', 'T-38', 'T6', 'HAWK', 'GR4', 'TORNADO', 'FIGHTER',
    ])
  ) {
    const isTandemOnly = hasAny(['SU30', 'SU-30', 'F15E', 'F16D', 'F18D', 'F18F', 'T38', 'T-38', 'T6', 'HAWK', 'GR4']);
    const isSingleOnly = hasAny(['F16C', 'F18E', 'F15C']);
    const label = hasAny(['EUFI', 'TYPH', 'EUROFIGHTER'])
      ? 'Eurofighter Typhoon'
      : hasAny(['RFAL', 'RAFALE'])
        ? 'Dassault Rafale'
        : hasAny(['SU30', 'SU-30'])
          ? 'Sukhoi Su-30'
          : hasAny(['F18', 'F-18', 'FA18'])
            ? 'F/A-18 Hornet / Super Hornet'
            : hasAny(['F16', 'F-16'])
              ? 'F-16 Fighting Falcon'
              : hasAny(['F15', 'F-15'])
                ? 'F-15 Eagle'
                : 'Tactical Fighter Jet';

    const singleDeck: CabinDeck = {
      name: 'Single-Seat',
      sections: [
        {
          name: 'Front Cockpit',
          blocks: [['PLT']],
          startRow: 1,
          endRow: 1,
          seatBadges: { '1PLT': 'PILOT' },
          note: 'Zero-zero ejection seat · bubble canopy · HOTAS controls',
        },
      ],
    };

    const tandemDeck: CabinDeck = {
      name: 'Tandem Twin (2-Seat)',
      sections: [
        {
          name: 'Tandem Cockpit',
          blocks: [['CREW']],
          startRow: 1,
          endRow: 2,
          seatBadges: { '1CREW': 'PLT', '2CREW': 'WSO' },
          note: 'Row 1: Pilot (front) · Row 2: Weapons Systems Officer / Instructor (rear)',
        },
      ],
    };

    return {
      label,
      family: isTandemOnly ? 'Tandem 2-Seat Cockpit' : isSingleOnly ? 'Single-Seat Cockpit' : 'Fighter Cockpit (1 or 2-Seat)',
      approxSeats: isSingleOnly ? 1 : 2,
      mode: 'fighter',
      note: 'No aisle or passenger cabin — pressurized ejection seat cockpit(s) arranged in centerline tandem.',
      decks: isTandemOnly ? [tandemDeck] : isSingleOnly ? [singleDeck] : [tandemDeck, singleDeck],
    };
  }

  // --- MILITARY AIRLIFTERS & CARGO TROOP TRANSPORTS ---
  if (hasAny(['C17', 'C-17', 'GLOBEMASTER'])) {
    return {
      label: 'Boeing C-17 Globemaster III',
      family: 'Military Strategic Airlifter',
      approxSeats: 102,
      mode: 'cargo',
      note: 'Dual layout: fold-down canvas sidewall jump seats + twin centerline back-to-back troop rows. Rear loading ramp.',
      decks: [
        {
          name: 'Cargo / Troop Bay',
          sections: [
            {
              name: 'Flight Deck',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: { '1PLT': 'AC', '1COP': 'CP' },
              note: '2 pilots + loadmaster station',
            },
            {
              name: 'Troop Seating (Side + Center)',
              blocks: [['L'], ['C1', 'C2'], ['R']],
              startRow: 2,
              endRow: 26,
              seatBadges: { L: 'WALL', C1: 'CTR', C2: 'CTR', R: 'WALL' },
              note: 'Inward-facing sidewall benches + centerline rows (up to 102 paratroopers)',
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['C130', 'C30J', 'C-130', 'HERCULES', 'A400', 'IL76', 'C295', 'AN12'])) {
    return {
      label: hasAny(['A400']) ? 'Airbus A400M Atlas' : 'C-130 Hercules / Airlifter',
      family: 'Tactical Airlifter',
      approxSeats: 64,
      mode: 'cargo',
      note: 'Longitudinal canvas web benches along left & right fuselage walls facing inward toward the open cargo floor.',
      decks: [
        {
          name: 'Troop Deck',
          sections: [
            {
              name: 'Flight Deck',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: { '1PLT': 'PLT', '1COP': 'COP' },
            },
            {
              name: 'Sidewall Jump Seats',
              blocks: [['L'], ['R']],
              startRow: 2,
              endRow: 33,
              seatBadges: { L: 'PORT', R: 'STBD' },
              note: '64–92 paratroopers facing center aisle · fold flat for pallets',
            },
          ],
        },
      ],
    };
  }

  // --- HELICOPTERS (TYPE-SPECIFIC REAL-WORLD LAYOUTS) ---
  if (hasAny(['CH47', 'H47', 'CHINOOK', 'MI8', 'MI17'])) {
    return {
      label: hasAny(['MI8', 'MI17']) ? 'Mil Mi-8 / Mi-17' : 'CH-47 Chinook',
      family: 'Heavy-Lift Rotorcraft',
      approxSeats: 35,
      mode: 'helicopter',
      note: 'Tandem-rotor heavy transport with 2 pilots and continuous inward-facing canvas troop benches down both walls.',
      decks: [
        {
          name: 'Troop Cabin',
          sections: [
            {
              name: 'Cockpit',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: { '1PLT': 'PLT', '1COP': 'COP' },
            },
            {
              name: 'Wall Jump Benches',
              blocks: [['L'], ['R']],
              startRow: 2,
              endRow: 17,
              seatBadges: { L: 'PORT', R: 'STBD' },
              note: 'Inward-facing jump seats · rear loading ramp aft',
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['H60', 'UH60', 'BLACKHAWK', 'S70'])) {
    return {
      label: 'UH-60 Black Hawk',
      family: 'Tactical Utility Helicopter',
      approxSeats: 13,
      mode: 'helicopter',
      note: '2 armored pilot seats + 11 crash-attenuating troop seats facing forward and across bulkhead benches.',
      decks: [
        {
          name: 'Tactical Cabin',
          sections: [
            {
              name: 'Cockpit',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: { '1PLT': 'PLT', '1COP': 'COP' },
            },
            {
              name: 'Troop Bench Rows',
              blocks: [['A', 'B', 'C', 'D']],
              startRow: 2,
              endRow: 4,
              note: 'High-density crash-worthy webbing seats · sliding doors both sides',
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['AW39', 'AW139', 'S92', 'S76', 'H175', 'H225'])) {
    return {
      label: hasAny(['S92']) ? 'Sikorsky S-92' : hasAny(['S76']) ? 'Sikorsky S-76' : 'AW139 / Medium Twin Heli',
      family: 'Medium Twin Rotorcraft',
      approxSeats: 14,
      mode: 'helicopter',
      note: 'Wide intermediate cabin: 2-pilot cockpit plus 12–15 passenger seats (corporate club or 3-row offshore layout).',
      decks: [
        {
          name: 'Cabin',
          sections: [
            {
              name: 'Cockpit',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: { '1PLT': 'PLT', '1COP': 'COP' },
            },
            {
              name: 'Main Cabin (3-4 Abreast)',
              blocks: [['A', 'B'], ['C', 'D']],
              startRow: 2,
              endRow: 4,
              note: 'Forward- or club-facing leather cabin seats',
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['H145', 'EC45', 'H135', 'EC35', 'H125', 'AS50', 'B407', 'B412', 'B429', 'R44', 'R22', 'R66', 'HELI'])) {
    const r44Deck: CabinDeck = {
      name: 'R44 (4-Seat)',
      sections: [
        {
          name: 'Enclosed Cabin',
          blocks: [['A', 'B']],
          startRow: 1,
          endRow: 2,
          seatBadges: { '1A': 'PLT', '1B': 'COP', '2A': 'PAX', '2B': 'PAX' },
          note: 'Side-by-side 2+2 bench seating under panoramic bubble canopy',
        },
      ],
    };
    const b407Deck: CabinDeck = {
      name: 'Bell 407 (7-Seat)',
      sections: [
        {
          name: 'Front Cockpit',
          blocks: [['A', 'B']],
          startRow: 1,
          endRow: 1,
          seatBadges: { '1A': 'PLT', '1B': 'PAX' },
        },
        {
          name: 'Rear Club Limo',
          blocks: [['A', 'B', 'C']],
          startRow: 2,
          endRow: 3,
          seatBadges: { '2A': 'REAR', '2B': 'REAR', '3A': 'FWD', '3B': 'FWD', '3C': 'FWD' },
          note: 'Face-to-face club cabin (2 rear-facing + 3 forward-facing)',
        },
      ],
    };
    const h145Deck: CabinDeck = {
      name: 'H145 (10-Seat)',
      sections: [
        {
          name: 'Cockpit',
          blocks: [['PLT', 'COP']],
          startRow: 1,
          endRow: 1,
          seatBadges: { '1PLT': 'PLT', '1COP': 'COP' },
        },
        {
          name: 'Flat Utility Cabin',
          blocks: [['A', 'B'], ['C', 'D']],
          startRow: 2,
          endRow: 3,
          note: '8 passenger seats in flat-floor club or forward layout · clamshell rear doors',
        },
      ],
    };

    if (hasAny(['H145', 'EC45', 'H135', 'EC35'])) {
      return {
        label: 'Airbus H145 / H135',
        family: 'Light Twin Helicopter',
        approxSeats: 10,
        mode: 'helicopter',
        note: 'Modular flat-floor cabin supporting EMS, VIP club, or 8–10 passenger transport behind 2 pilots.',
        decks: [h145Deck, r44Deck],
      };
    }
    if (hasAny(['B407', 'B429'])) {
      return {
        label: 'Bell 407',
        family: 'Light Turbine Helicopter',
        approxSeats: 7,
        mode: 'helicopter',
        note: '7-seat club-limousine turbine rotorcraft: 1 pilot + 1 front pax + 5-seat rear face-to-face club.',
        decks: [b407Deck],
      };
    }
    if (hasAny(['R22'])) {
      return {
        label: 'Robinson R22',
        family: '2-Seat Piston Helicopter',
        approxSeats: 2,
        mode: 'helicopter',
        note: 'Compact side-by-side 2-seat training cockpit.',
        decks: [
          {
            name: 'Cockpit',
            sections: [
              { name: 'Side-by-Side', blocks: [['A', 'B']], startRow: 1, endRow: 1, seatBadges: { '1A': 'PLT', '1B': 'PAX' } },
            ],
          },
        ],
      };
    }
    return {
      label: 'Light Utility Helicopters',
      family: 'Rotorcraft Cabins',
      approxSeats: 4,
      mode: 'helicopter',
      note: 'Switch tabs below to inspect real cabin layouts across R44 (4-seat), Bell 407 (7-seat club), and H145 (10-seat utility).',
      decks: [r44Deck, b407Deck, h145Deck],
    };
  }

  // --- COMMERCIAL AIRLINERS ---
  if (hasAny(['A388', 'A380'])) {
    return {
      label: 'Airbus A380-800',
      family: 'Super Jumbo (Dual Deck)',
      approxSeats: 516,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Deck',
          sections: [
            { name: 'First', blocks: [['A'], ['E', 'F'], ['K']], startRow: 1, endRow: 4 },
            {
              name: 'Economy Forward',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F', 'G'], ['H', 'J', 'K']],
              startRow: 41,
              endRow: 58,
              exitRows: [41, 52],
              wingRange: [45, 58],
            },
            {
              name: 'Economy Aft',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F', 'G'], ['H', 'J', 'K']],
              startRow: 66,
              endRow: 82,
              exitRows: [66],
            },
          ],
        },
        {
          name: 'Upper Deck',
          sections: [
            { name: 'Business', blocks: [['A'], ['E', 'F'], ['K']], startRow: 6, endRow: 20 },
            {
              name: 'Premium / Economy',
              blocks: [['A', 'B'], ['D', 'E', 'F', 'G'], ['J', 'K']],
              startRow: 26,
              endRow: 38,
              exitRows: [26],
              wingRange: [28, 36],
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['B744', 'B748', '747'])) {
    return {
      label: 'Boeing 747',
      family: 'Jumbo (Dual Deck)',
      approxSeats: 410,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Deck',
          sections: [
            { name: 'First / Nose', blocks: [['A'], ['D', 'E'], ['K']], startRow: 1, endRow: 5 },
            {
              name: 'Premium Economy',
              blocks: [['A', 'B'], ['D', 'E', 'F', 'G'], ['J', 'K']],
              startRow: 20,
              endRow: 25,
              exitRows: [20],
            },
            {
              name: 'Economy',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F', 'G'], ['H', 'J', 'K']],
              startRow: 30,
              endRow: 54,
              exitRows: [30, 42],
              wingRange: [33, 47],
            },
          ],
        },
        {
          name: 'Upper Deck',
          sections: [
            { name: 'Business', blocks: [['A', 'B'], ['J', 'K']], startRow: 60, endRow: 70, exitRows: [64] },
          ],
        },
      ],
    };
  }

  if (hasAny(['B77W', 'B772', 'B773', 'B77L', '777', '77X'])) {
    return {
      label: 'Boeing 777',
      family: 'Widebody Twin',
      approxSeats: 368,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Deck',
          sections: [
            { name: 'Business', blocks: [['A'], ['D', 'G'], ['K']], startRow: 1, endRow: 10 },
            {
              name: 'Premium Economy',
              blocks: [['A', 'B'], ['D', 'E', 'F', 'G'], ['J', 'K']],
              startRow: 14,
              endRow: 18,
              exitRows: [14],
            },
            {
              name: 'Economy',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F', 'G'], ['H', 'J', 'K']],
              startRow: 21,
              endRow: 46,
              exitRows: [21, 34],
              wingRange: [24, 38],
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['A359', 'A35K', 'A350', 'B788', 'B789', 'B78X', '787', 'DREAMLINER'])) {
    return {
      label: raw.includes('35') ? 'Airbus A350' : 'Boeing 787 Dreamliner',
      family: 'Widebody Composite Twin',
      approxSeats: 300,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Deck',
          sections: [
            { name: 'Business', blocks: [['A'], ['D', 'G'], ['K']], startRow: 1, endRow: 9 },
            {
              name: 'Premium Economy',
              blocks: [['A', 'B'], ['D', 'E', 'G'], ['J', 'K']],
              startRow: 15,
              endRow: 19,
              exitRows: [15],
            },
            {
              name: 'Economy',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F'], ['G', 'H', 'J']],
              startRow: 22,
              endRow: 44,
              exitRows: [22, 33],
              wingRange: [25, 37],
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['A332', 'A333', 'A338', 'A339', 'A330', 'A343', 'A346', 'A340', 'A306'])) {
    return {
      label: 'Airbus A330 / A340',
      family: 'Widebody',
      approxSeats: 277,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Deck',
          sections: [
            { name: 'Business', blocks: [['A'], ['D', 'G'], ['K']], startRow: 1, endRow: 8 },
            {
              name: 'Premium Economy',
              blocks: [['A', 'B'], ['D', 'E', 'G'], ['J', 'K']],
              startRow: 11,
              endRow: 14,
              exitRows: [11],
            },
            {
              name: 'Economy',
              blocks: [['A', 'C'], ['D', 'E', 'F', 'G'], ['H', 'K']],
              startRow: 17,
              endRow: 40,
              exitRows: [17, 29],
              wingRange: [20, 32],
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['B763', 'B764', '767'])) {
    return {
      label: 'Boeing 767',
      family: 'Mid-Widebody Twin',
      approxSeats: 224,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Deck',
          sections: [
            { name: 'Business', blocks: [['A'], ['D', 'F'], ['K']], startRow: 1, endRow: 7 },
            {
              name: 'Economy',
              blocks: [['A', 'B'], ['C', 'D', 'E'], ['F', 'G']],
              startRow: 16,
              endRow: 39,
              exitRows: [16, 21],
              wingRange: [19, 30],
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['BCS1', 'BCS3', 'A220', '220'])) {
    return {
      label: 'Airbus A220',
      family: 'Regional Narrowbody',
      approxSeats: 130,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Deck',
          sections: [
            { name: 'Business', blocks: [['A', 'C'], ['D', 'F']], startRow: 1, endRow: 3 },
            {
              name: 'Economy',
              blocks: [['A', 'B'], ['D', 'E', 'F']],
              startRow: 6,
              endRow: 28,
              exitRows: [16, 17],
              wingRange: [13, 21],
            },
          ],
        },
      ],
    };
  }

  if (
    hasAny([
      'E170', 'E175', 'E190', 'E195', 'E75L', 'E290', 'E295', 'EMBRAER',
      'CRJ2', 'CRJ7', 'CRJ9', 'CRJX', 'CRJ', 'AT72', 'AT75', 'AT76', 'ATR',
      'DH8D', 'DHC8', 'DASH',
    ])
  ) {
    return {
      label: 'Regional Jet / Turboprop',
      family: 'Regional 2-2',
      approxSeats: 84,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Deck',
          sections: [
            { name: 'First / Forward', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 3 },
            {
              name: 'Economy',
              blocks: [['A', 'B'], ['C', 'D']],
              startRow: 5,
              endRow: 22,
              exitRows: [11, 12],
              wingRange: [9, 15],
            },
          ],
        },
      ],
    };
  }

  if (hasAny(['GLF', 'G650', 'G550', 'CL3', 'CL6', 'C56', 'C68', 'FA7', 'FA8', 'LJ', 'E55', 'PC12', 'TBM', 'GULF', 'CITATION', 'GLOBAL', 'LEAR'])) {
    return {
      label: 'Business Jet',
      family: 'Executive 1-1',
      approxSeats: 14,
      mode: 'aircraft',
      decks: [
        {
          name: 'Main Cabin',
          sections: [{ name: 'Club Suites', blocks: [['A'], ['B']], startRow: 1, endRow: 7, exitRows: [3] }],
        },
      ],
    };
  }

  if (hasAny(['C172', 'C182', 'C152', 'PA28', 'SR22', 'DA40', 'CESSNA', 'PIPER', 'CIRRUS'])) {
    return {
      label: 'Light GA Aircraft',
      family: 'Compact 2-Seat Rows',
      approxSeats: 4,
      mode: 'aircraft',
      note: '4-seat high/low-wing trainer: pilot + co-pilot front row, 2 passenger seats rear.',
      decks: [
        {
          name: 'Cabin',
          sections: [
            {
              name: 'Cockpit & Rear Bench',
              blocks: [['A', 'B']],
              startRow: 1,
              endRow: 2,
              seatBadges: { '1A': 'PLT', '1B': 'COP', '2A': 'PAX', '2B': 'PAX' },
            },
          ],
        },
      ],
    };
  }

  return {
    label: 'Narrowbody Jet (A320 / B737)',
    family: 'Single-Aisle 3-3',
    approxSeats: 180,
    mode: 'aircraft',
    decks: [
      {
        name: 'Main Deck',
        sections: [
          { name: 'Business / First', blocks: [['A', 'C'], ['D', 'F']], startRow: 1, endRow: 4 },
          { name: 'Economy Plus', blocks: [['A', 'B', 'C'], ['D', 'E', 'F']], startRow: 6, endRow: 10 },
          {
            name: 'Economy',
            blocks: [['A', 'B', 'C'], ['D', 'E', 'F']],
            startRow: 11,
            endRow: 30,
            exitRows: [12, 13],
            wingRange: [10, 19],
          },
        ],
      },
    ],
  };
}

/**
 * Real-world train coach seating & berth layouts verified across global operators:
 * Shinkansen N700S, Eurostar e320, DB ICE 3neo/4, TGV Duplex, Amtrak Acela,
 * Indian Railways Vande Bharat, Shatabdi/Tejas, Rajdhani/Duronto LHB (3AC/2AC/1AC/SL),
 * Metro longitudinal benches, and Locomotive dual-cab crew stations.
 */
export function resolveTrainSeatMap(idOrName?: string | null): SeatMapSpec {
  const raw = (idOrName ?? '').trim().toUpperCase();
  const hasAny = (keys: string[]) => keys.some((k) => raw === k || raw.includes(k));

  // Locomotives (dual-cab 2-crew — NOT passenger coaches)
  if (hasAny(['WAP7', 'WAP-7', 'WAP5', 'WAP-5', 'WAG12', 'WAG-12', 'WDP4', 'WDP-4', 'LOCO', 'LOCOMOTIVE'])) {
    return {
      label: idOrName || 'Electric / Diesel Locomotive',
      family: 'Dual-Cab Crew Layout',
      approxSeats: 4,
      mode: 'cab',
      note: 'No passenger seating — dual driver cabs (Cab 1 front & Cab 2 rear), each staffed by Loco Pilot (LP) and Assistant Loco Pilot (ALP).',
      decks: [
        {
          name: 'Cab 1 (Front)',
          sections: [
            {
              name: 'Driver Console',
              blocks: [['LP', 'ALP']],
              startRow: 1,
              endRow: 1,
              seatBadges: { '1LP': 'PILOT', '1ALP': 'ASST' },
              note: 'Forward traction control desk & cab signalling',
            },
          ],
        },
        {
          name: 'Cab 2 (Rear)',
          sections: [
            {
              name: 'Driver Console',
              blocks: [['ALP', 'LP']],
              startRow: 1,
              endRow: 1,
              seatBadges: { '1LP': 'PILOT', '1ALP': 'ASST' },
              note: 'Reverse-end driving cab (identical mirrored layout)',
            },
          ],
        },
      ],
    };
  }

  // Metro / Rapid Transit (longitudinal wall benches)
  if (hasAny(['METRO', 'DMRC', 'KMRL', 'BMRCL', 'CMRL', 'HMRL', 'MMRCL', 'JMRC', 'GMRC', 'AQUA LINE'])) {
    return {
      label: idOrName || 'Urban Metro Coach',
      family: 'Longitudinal Bench Seating',
      approxSeats: 44,
      mode: 'train',
      note: 'Sidewall longitudinal benches facing the wide standing aisle to maximize boarding speed across 4 doors per side.',
      decks: [
        {
          name: 'Standard Coach',
          sections: [
            {
              name: 'Longitudinal Benches',
              blocks: [['L'], ['R']],
              startRow: 1,
              endRow: 22,
              exitRows: [4, 10, 16, 22],
              seatBadges: { L: 'WALL', R: 'WALL' },
              note: 'Doors marked by amber dividers · reserved priority & wheelchair bay near ends',
            },
          ],
        },
      ],
    };
  }

  // Shinkansen N700S (Japan)
  if (hasAny(['SHINKANSEN', 'N700', 'BULLET'])) {
    return {
      label: 'Shinkansen N700S',
      family: 'High-Speed Rail (3-2 / 2-2)',
      approxSeats: 85,
      mode: 'train',
      note: 'Ordinary Cars use 3-2 (A-B-C | D-E); Green Cars (1st Class) upgrade to wider 2-2 (A-B | C-D) reclining seats.',
      decks: [
        {
          name: 'Ordinary Car (3-2)',
          sections: [
            { name: 'Standard Reserved', blocks: [['A', 'B', 'C'], ['D', 'E']], startRow: 1, endRow: 20, note: 'Seats E/A offer Mt. Fuji views on Tokaido line' },
          ],
        },
        {
          name: 'Green Car (2-2)',
          sections: [
            { name: 'First Class', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 17, note: 'Extra legroom, footrests & wide recline' },
          ],
        },
      ],
    };
  }

  // Eurostar e320 (UK / France / Belgium / Netherlands)
  if (hasAny(['EUROSTAR', 'E320', '374', 'VELARO'])) {
    return {
      label: 'Eurostar e320 (Class 374)',
      family: 'High-Speed Rail (2-2 / 2-1)',
      approxSeats: 76,
      mode: 'train',
      note: 'Standard keeps spacious 2-2 across all coaches; Plus / Premier upgrade to 2-1 with solo seats.',
      decks: [
        {
          name: 'Standard (2-2)',
          sections: [
            { name: 'Standard Coach', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 19, note: 'Mix of airline-style & face-to-face table bays' },
          ],
        },
        {
          name: 'Premier / Business (2-1)',
          sections: [
            { name: 'Premier Coach', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 14, note: 'Solo window seats on side A · power sockets at every seat' },
          ],
        },
      ],
    };
  }

  // DB ICE 3neo / ICE 4 (Germany)
  if (hasAny(['ICE', 'DEUTSCHE', '408'])) {
    return {
      label: 'DB ICE 3neo / ICE 4',
      family: 'High-Speed Rail (2-2 / 2-1)',
      approxSeats: 76,
      mode: 'train',
      note: 'Deutsche Bahn standard: 2nd Class in 2-2 layout, 1st Class in spacious 2-1 layout with quiet zones.',
      decks: [
        {
          name: '2nd Class (2-2)',
          sections: [
            { name: 'Standard Saloon', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 19 },
          ],
        },
        {
          name: '1st Class (2-1)',
          sections: [
            { name: 'First Class', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 14 },
          ],
        },
      ],
    };
  }

  // TGV Duplex (France — bi-level)
  if (hasAny(['TGV', 'DUPLEX'])) {
    return {
      label: 'TGV Duplex',
      family: 'Bi-Level High-Speed (2-2 / 2-1)',
      approxSeats: 96,
      mode: 'train',
      note: 'Double-decker high-speed trainset offering 2-2 in 2nd Class and 2-1 in 1st Class across both lower & upper decks.',
      decks: [
        {
          name: 'Upper Deck (2nd)',
          sections: [{ name: '2nd Class Upper', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 15 }],
        },
        {
          name: 'Lower Deck (2nd)',
          sections: [{ name: '2nd Class Lower', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 11 }],
        },
        {
          name: 'Upper Deck (1st)',
          sections: [{ name: '1st Class Upper', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 12 }],
        },
        {
          name: 'Lower Deck (1st)',
          sections: [{ name: '1st Class Lower', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 9 }],
        },
      ],
    };
  }

  // Amtrak Acela (USA)
  if (hasAny(['ACELA', 'AMTRAK'])) {
    return {
      label: 'Amtrak Acela',
      family: 'Northeast Corridor (2-2 / 2-1)',
      approxSeats: 65,
      mode: 'train',
      note: 'Daytime high-speed trainset: Business Class uses 2-2 with select 4-seat club tables; First Class uses 2-1.',
      decks: [
        {
          name: 'Business (2-2)',
          sections: [{ name: 'Business Class', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 16 }],
        },
        {
          name: 'First (2-1)',
          sections: [{ name: 'First Class', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 14 }],
        },
      ],
    };
  }

  // Vande Bharat Express (India)
  if (hasAny(['VANDE', 'TRAIN 18', '22436', '22439', '20901', '22223', '20607', '20661'])) {
    return {
      label: 'Vande Bharat Express',
      family: 'Indian High-Speed EMU (3-2 / 2-2)',
      approxSeats: 78,
      mode: 'train',
      note: 'Chair Car (CC) runs 3-2 seating (~78 seats/coach); Executive Chair Car (EC) runs wider 2-2 rotating seats (52 seats/coach).',
      decks: [
        {
          name: 'Chair Car (CC · 3-2)',
          sections: [
            {
              name: 'AC Chair Car',
              blocks: [['A', 'B', 'C'], ['D', 'E']],
              startRow: 1,
              endRow: 16,
              seatBadges: { A: 'WIN', C: 'AIS', D: 'AIS', E: 'WIN' },
              note: 'Reclining economy seating with drop tables & charging outlets',
            },
          ],
        },
        {
          name: 'Executive (EC · 2-2)',
          sections: [
            {
              name: 'Executive Class',
              blocks: [['A', 'B'], ['C', 'D']],
              startRow: 1,
              endRow: 13,
              seatBadges: { A: 'WIN', B: 'AIS', C: 'AIS', D: 'WIN' },
              note: '180° rotating seats facing direction of travel',
            },
          ],
        },
      ],
    };
  }

  // Shatabdi / Tejas / Jan Shatabdi daytime Chair Car trains
  if (hasAny(['SHATABDI', 'TEJAS', 'GATIMAAN', '12002', '82501', '12050'])) {
    return {
      label: hasAny(['TEJAS', '82501']) ? 'Tejas Express' : 'Shatabdi Express',
      family: 'Indian LHB Chair Car (3-2 / 2-2)',
      approxSeats: 78,
      mode: 'train',
      note: 'Daytime AC intercity express: 3-2 AC Chair Car (CC, 78 seats) and 2-2 Executive Class (EC, 56 seats).',
      decks: [
        {
          name: 'Chair Car (CC · 3-2)',
          sections: [
            { name: 'AC Chair Car', blocks: [['A', 'B', 'C'], ['D', 'E']], startRow: 1, endRow: 16, seatBadges: { A: 'WIN', E: 'WIN' } },
          ],
        },
        {
          name: 'Executive (EC · 2-2)',
          sections: [
            { name: 'Executive Class', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 14, seatBadges: { A: 'WIN', D: 'WIN' } },
          ],
        },
      ],
    };
  }

  // Indian Railways Overnight LHB Express (Rajdhani, Duronto, generic Indian express)
  return {
    label: idOrName || 'Indian Railways LHB Express',
    family: 'Sleeper / AC Coach Berths',
    approxSeats: 72,
    mode: 'train',
    note: 'Standard LHB bay cycle: 3AC (72 berths: LB/MB/UB + SL/SU), 2AC (52 berths: LB/UB + SL/SU), 1AC (18–24 private Cabins/Coupes), Sleeper (80 berths).',
    decks: [
      {
        name: 'AC 3-Tier (3A · 72)',
        sections: [
          {
            name: '9 Bays × 8 Berths',
            blocks: [['LB1', 'MB1', 'UB1'], ['SL', 'SU']],
            startRow: 1,
            endRow: 9,
            seatBadges: { LB1: 'LB', MB1: 'MB', UB1: 'UB', SL: 'SL', SU: 'SU' },
            note: 'Each row represents a bay stack (facing pair mirrors LB/MB/UB) + Side Lower / Upper',
          },
        ],
      },
      {
        name: 'AC 2-Tier (2A · 52)',
        sections: [
          {
            name: '9 Bays × 6 Berths',
            blocks: [['LB', 'UB'], ['SL', 'SU']],
            startRow: 1,
            endRow: 9,
            seatBadges: { LB: 'LOWER', UB: 'UPPER', SL: 'SIDE L', SU: 'SIDE U' },
            note: 'No middle berth — extra headroom & privacy curtains',
          },
        ],
      },
      {
        name: 'AC First (1A · 24)',
        sections: [
          {
            name: 'Cabins & Coupes',
            blocks: [['L1', 'U1'], ['L2', 'U2']],
            startRow: 1,
            endRow: 6,
            seatBadges: { L1: 'LOW', U1: 'UP', L2: 'LOW', U2: 'UP' },
            note: 'Lockable 4-berth Cabins & 2-berth Coupes (no side berths)',
          },
        ],
      },
      {
        name: 'Sleeper (SL · 80)',
        sections: [
          {
            name: '10 Bays × 8 Berths',
            blocks: [['LB', 'MB', 'UB'], ['SL', 'SU']],
            startRow: 1,
            endRow: 10,
            seatBadges: { LB: 'LB', MB: 'MB', UB: 'UB', SL: 'SL', SU: 'SU' },
            note: 'Non-AC overnight sleeper coach layout',
          },
        ],
      },
    ],
  };
}
