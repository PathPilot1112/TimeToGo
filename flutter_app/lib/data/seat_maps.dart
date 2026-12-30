/// Realistic per-aircraft, fighter cockpit, helicopter cabin, and train coach seating layouts.
enum SeatMapMode { aircraft, fighter, helicopter, cargo, train, cab }

class CabinDeck {
  final String name;
  final List<CabinSection> sections;

  const CabinDeck({required this.name, required this.sections});
}

class CabinSection {
  final String name;
  final List<List<String>> blocks;
  final int startRow;
  final int endRow;
  final List<int> exitRows;
  final (int, int)? wingRange;
  final Map<String, String> seatBadges;
  final String? note;

  const CabinSection({
    required this.name,
    required this.blocks,
    required this.startRow,
    required this.endRow,
    this.exitRows = const [],
    this.wingRange,
    this.seatBadges = const {},
    this.note,
  });

  String get layoutCode => blocks.map((b) => b.length).join('-');
  int get seatsPerRow => blocks.fold(0, (s, b) => s + b.length);
  int get rowCount => endRow - startRow + 1;

  String? badgeFor(int row, String letter) =>
      seatBadges['$row$letter'] ?? seatBadges[letter];
}

class SeatMapSpec {
  final String label;
  final String family;
  final int approxSeats;
  final SeatMapMode mode;
  final String? note;
  final List<CabinDeck> decks;

  const SeatMapSpec({
    required this.label,
    required this.family,
    required this.approxSeats,
    this.mode = SeatMapMode.aircraft,
    this.note,
    required this.decks,
  });
}

SeatMapSpec resolveSeatMap(String? typeCodeOrName) {
  final raw = (typeCodeOrName ?? '').trim().toUpperCase();
  bool hasAny(List<String> keys) => keys.any((k) => raw == k || raw.contains(k));

  // --- SINGLE-SEAT STEALTH / AIR-SUPERIORITY FIGHTERS ---
  if (hasAny(['F35', 'F-35', 'F22', 'F-22', 'A10', 'A-10', 'MG29', 'MIG29', 'SU27', 'SU35', 'J20'])) {
    final isF35 = hasAny(['F35', 'F-35']);
    final isF22 = hasAny(['F22', 'F-22']);
    return SeatMapSpec(
      label: isF35 ? 'F-35 Lightning II' : isF22 ? 'F-22 Raptor' : (raw.isNotEmpty ? raw : 'Fighter Jet'),
      family: 'Single-Seat Fighter Cockpit',
      approxSeats: 1,
      mode: SeatMapMode.fighter,
      note: isF35
          ? 'Strictly single-seat US16E ejection seat with 20×8 in panoramic touchscreen & HMDS visor.'
          : isF22
              ? 'Single-seat air-superiority cockpit built for sensor fusion and stealth volume.'
              : 'Single-seat high-G ejection cockpit beneath a bubble canopy. No passenger cabin.',
      decks: const [
        CabinDeck(
          name: 'Cockpit',
          sections: [
            CabinSection(
              name: 'Ejection Seat',
              blocks: [['PLT']],
              startRow: 1,
              endRow: 1,
              seatBadges: {'1PLT': '1-SEAT'},
              note: 'Centerline pilot station · HOTAS controls',
            ),
          ],
        ),
      ],
    );
  }

  // --- MULTI-ROLE FIGHTERS (SINGLE & TANDEM TWO-SEAT) ---
  if (hasAny([
    'EUFI', 'TYPH', 'EUROFIGHTER', 'RFAL', 'RAFALE',
    'F16', 'F-16', 'F18', 'F-18', 'FA18', 'F15', 'F-15',
    'SU30', 'SU-30', 'T38', 'T-38', 'T6', 'HAWK', 'GR4', 'TORNADO', 'FIGHTER',
  ])) {
    final isTandemOnly = hasAny(['SU30', 'SU-30', 'F15E', 'F16D', 'F18D', 'F18F', 'T38', 'T-38', 'T6', 'HAWK', 'GR4']);
    final isSingleOnly = hasAny(['F16C', 'F18E', 'F15C']);
    final label = hasAny(['EUFI', 'TYPH', 'EUROFIGHTER'])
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

    const singleDeck = CabinDeck(
      name: 'Single-Seat',
      sections: [
        CabinSection(
          name: 'Front Cockpit',
          blocks: [['PLT']],
          startRow: 1,
          endRow: 1,
          seatBadges: {'1PLT': 'PILOT'},
          note: 'Zero-zero ejection seat · bubble canopy · HOTAS controls',
        ),
      ],
    );
    const tandemDeck = CabinDeck(
      name: 'Tandem Twin (2-Seat)',
      sections: [
        CabinSection(
          name: 'Tandem Cockpit',
          blocks: [['CREW']],
          startRow: 1,
          endRow: 2,
          seatBadges: {'1CREW': 'PLT', '2CREW': 'WSO'},
          note: 'Row 1: Pilot (front) · Row 2: Weapons Systems Officer / Instructor (rear)',
        ),
      ],
    );

    return SeatMapSpec(
      label: label,
      family: isTandemOnly
          ? 'Tandem 2-Seat Cockpit'
          : isSingleOnly
              ? 'Single-Seat Cockpit'
              : 'Fighter Cockpit (1 or 2-Seat)',
      approxSeats: isSingleOnly ? 1 : 2,
      mode: SeatMapMode.fighter,
      note: 'No aisle or passenger cabin — pressurized ejection seat cockpit(s) arranged in centerline tandem.',
      decks: isTandemOnly
          ? const [tandemDeck]
          : isSingleOnly
              ? const [singleDeck]
              : const [tandemDeck, singleDeck],
    );
  }

  // --- MILITARY AIRLIFTERS & CARGO TROOP TRANSPORTS ---
  if (hasAny(['C17', 'C-17', 'GLOBEMASTER'])) {
    return const SeatMapSpec(
      label: 'Boeing C-17 Globemaster III',
      family: 'Military Strategic Airlifter',
      approxSeats: 102,
      mode: SeatMapMode.cargo,
      note: 'Dual layout: fold-down canvas sidewall jump seats + twin centerline troop rows. Rear loading ramp.',
      decks: [
        CabinDeck(
          name: 'Cargo / Troop Bay',
          sections: [
            CabinSection(
              name: 'Flight Deck',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: {'1PLT': 'AC', '1COP': 'CP'},
            ),
            CabinSection(
              name: 'Troop Seating',
              blocks: [['L'], ['C1', 'C2'], ['R']],
              startRow: 2,
              endRow: 26,
              seatBadges: {'L': 'WALL', 'C1': 'CTR', 'C2': 'CTR', 'R': 'WALL'},
              note: 'Sidewall benches + centerline rows (up to 102 paratroopers)',
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['C130', 'C30J', 'C-130', 'HERCULES', 'A400', 'IL76', 'C295', 'AN12'])) {
    return SeatMapSpec(
      label: hasAny(['A400']) ? 'Airbus A400M Atlas' : 'C-130 Hercules / Airlifter',
      family: 'Tactical Airlifter',
      approxSeats: 64,
      mode: SeatMapMode.cargo,
      note: 'Longitudinal canvas web benches along left & right walls facing inward toward the cargo floor.',
      decks: const [
        CabinDeck(
          name: 'Troop Deck',
          sections: [
            CabinSection(
              name: 'Flight Deck',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: {'1PLT': 'PLT', '1COP': 'COP'},
            ),
            CabinSection(
              name: 'Sidewall Jump Seats',
              blocks: [['L'], ['R']],
              startRow: 2,
              endRow: 33,
              seatBadges: {'L': 'PORT', 'R': 'STBD'},
              note: '64–92 paratroopers facing center aisle · fold flat for pallets',
            ),
          ],
        ),
      ],
    );
  }

  // --- HELICOPTERS ---
  if (hasAny(['CH47', 'H47', 'CHINOOK', 'MI8', 'MI17'])) {
    return SeatMapSpec(
      label: hasAny(['MI8', 'MI17']) ? 'Mil Mi-8 / Mi-17' : 'CH-47 Chinook',
      family: 'Heavy-Lift Rotorcraft',
      approxSeats: 35,
      mode: SeatMapMode.helicopter,
      note: 'Tandem-rotor heavy transport: 2 pilots + continuous inward-facing canvas troop benches along both walls.',
      decks: const [
        CabinDeck(
          name: 'Troop Cabin',
          sections: [
            CabinSection(
              name: 'Cockpit',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: {'1PLT': 'PLT', '1COP': 'COP'},
            ),
            CabinSection(
              name: 'Wall Jump Benches',
              blocks: [['L'], ['R']],
              startRow: 2,
              endRow: 17,
              seatBadges: {'L': 'PORT', 'R': 'STBD'},
              note: 'Inward-facing jump seats · rear loading ramp aft',
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['H60', 'UH60', 'BLACKHAWK', 'S70'])) {
    return const SeatMapSpec(
      label: 'UH-60 Black Hawk',
      family: 'Tactical Utility Helicopter',
      approxSeats: 13,
      mode: SeatMapMode.helicopter,
      note: '2 armored pilot seats + 11 crash-attenuating troop seats inside the tactical cabin.',
      decks: [
        CabinDeck(
          name: 'Tactical Cabin',
          sections: [
            CabinSection(
              name: 'Cockpit',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: {'1PLT': 'PLT', '1COP': 'COP'},
            ),
            CabinSection(
              name: 'Troop Bench Rows',
              blocks: [['A', 'B', 'C', 'D']],
              startRow: 2,
              endRow: 4,
              note: 'Crash-worthy webbing seats · sliding doors both sides',
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['AW39', 'AW139', 'S92', 'S76', 'H175', 'H225'])) {
    return SeatMapSpec(
      label: hasAny(['S92']) ? 'Sikorsky S-92' : hasAny(['S76']) ? 'Sikorsky S-76' : 'AW139 / Medium Twin Heli',
      family: 'Medium Twin Rotorcraft',
      approxSeats: 14,
      mode: SeatMapMode.helicopter,
      note: 'Wide intermediate cabin: 2 pilots + 12–15 passenger seats (corporate club or offshore transport).',
      decks: const [
        CabinDeck(
          name: 'Cabin',
          sections: [
            CabinSection(
              name: 'Cockpit',
              blocks: [['PLT', 'COP']],
              startRow: 1,
              endRow: 1,
              seatBadges: {'1PLT': 'PLT', '1COP': 'COP'},
            ),
            CabinSection(
              name: 'Main Cabin',
              blocks: [['A', 'B'], ['C', 'D']],
              startRow: 2,
              endRow: 4,
              note: 'Forward- or club-facing cabin seats',
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['H145', 'EC45', 'H135', 'EC35', 'H125', 'AS50', 'B407', 'B412', 'B429', 'R44', 'R22', 'R66', 'HELI'])) {
    const r44Deck = CabinDeck(
      name: 'R44 (4-Seat)',
      sections: [
        CabinSection(
          name: 'Enclosed Cabin',
          blocks: [['A', 'B']],
          startRow: 1,
          endRow: 2,
          seatBadges: {'1A': 'PLT', '1B': 'COP', '2A': 'PAX', '2B': 'PAX'},
          note: 'Side-by-side 2+2 bench seating under bubble canopy',
        ),
      ],
    );
    const b407Deck = CabinDeck(
      name: 'Bell 407 (7-Seat)',
      sections: [
        CabinSection(
          name: 'Front Cockpit',
          blocks: [['A', 'B']],
          startRow: 1,
          endRow: 1,
          seatBadges: {'1A': 'PLT', '1B': 'PAX'},
        ),
        CabinSection(
          name: 'Rear Club Limo',
          blocks: [['A', 'B', 'C']],
          startRow: 2,
          endRow: 3,
          seatBadges: {'2A': 'REAR', '2B': 'REAR', '3A': 'FWD', '3B': 'FWD', '3C': 'FWD'},
          note: '2 rear-facing + 3 forward-facing club cabin',
        ),
      ],
    );
    const h145Deck = CabinDeck(
      name: 'H145 (10-Seat)',
      sections: [
        CabinSection(
          name: 'Cockpit',
          blocks: [['PLT', 'COP']],
          startRow: 1,
          endRow: 1,
          seatBadges: {'1PLT': 'PLT', '1COP': 'COP'},
        ),
        CabinSection(
          name: 'Flat Utility Cabin',
          blocks: [['A', 'B'], ['C', 'D']],
          startRow: 2,
          endRow: 3,
          note: '8 passenger seats in flat-floor club or forward layout',
        ),
      ],
    );

    if (hasAny(['H145', 'EC45', 'H135', 'EC35'])) {
      return const SeatMapSpec(
        label: 'Airbus H145 / H135',
        family: 'Light Twin Helicopter',
        approxSeats: 10,
        mode: SeatMapMode.helicopter,
        note: 'Modular flat-floor cabin supporting EMS, VIP club, or 8–10 passenger transport behind 2 pilots.',
        decks: [h145Deck, r44Deck],
      );
    }
    if (hasAny(['B407', 'B429'])) {
      return const SeatMapSpec(
        label: 'Bell 407',
        family: 'Light Turbine Helicopter',
        approxSeats: 7,
        mode: SeatMapMode.helicopter,
        note: '7-seat club-limousine turbine rotorcraft.',
        decks: [b407Deck],
      );
    }
    if (hasAny(['R22'])) {
      return const SeatMapSpec(
        label: 'Robinson R22',
        family: '2-Seat Piston Helicopter',
        approxSeats: 2,
        mode: SeatMapMode.helicopter,
        decks: [
          CabinDeck(
            name: 'Cockpit',
            sections: [
              CabinSection(
                name: 'Side-by-Side',
                blocks: [['A', 'B']],
                startRow: 1,
                endRow: 1,
                seatBadges: {'1A': 'PLT', '1B': 'PAX'},
              ),
            ],
          ),
        ],
      );
    }
    return const SeatMapSpec(
      label: 'Light Utility Helicopters',
      family: 'Rotorcraft Cabins',
      approxSeats: 4,
      mode: SeatMapMode.helicopter,
      note: 'Switch tabs to inspect R44 (4-seat), Bell 407 (7-seat club), and H145 (10-seat utility).',
      decks: [r44Deck, b407Deck, h145Deck],
    );
  }

  // --- COMMERCIAL AIRLINERS ---
  if (hasAny(['A388', 'A380'])) {
    return const SeatMapSpec(
      label: 'Airbus A380-800',
      family: 'Super Jumbo (Dual Deck)',
      approxSeats: 516,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(name: 'First', blocks: [['A'], ['E', 'F'], ['K']], startRow: 1, endRow: 4),
            CabinSection(
              name: 'Economy Forward',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F', 'G'], ['H', 'J', 'K']],
              startRow: 41,
              endRow: 58,
              exitRows: [41, 52],
              wingRange: (45, 58),
            ),
            CabinSection(
              name: 'Economy Aft',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F', 'G'], ['H', 'J', 'K']],
              startRow: 66,
              endRow: 82,
              exitRows: [66],
            ),
          ],
        ),
        CabinDeck(
          name: 'Upper Deck',
          sections: [
            CabinSection(name: 'Business', blocks: [['A'], ['E', 'F'], ['K']], startRow: 6, endRow: 20),
            CabinSection(
              name: 'Premium / Economy',
              blocks: [['A', 'B'], ['D', 'E', 'F', 'G'], ['J', 'K']],
              startRow: 26,
              endRow: 38,
              exitRows: [26],
              wingRange: (28, 36),
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['B744', 'B748', '747'])) {
    return const SeatMapSpec(
      label: 'Boeing 747',
      family: 'Jumbo (Dual Deck)',
      approxSeats: 410,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(name: 'First / Nose', blocks: [['A'], ['D', 'E'], ['K']], startRow: 1, endRow: 5),
            CabinSection(
              name: 'Premium Economy',
              blocks: [['A', 'B'], ['D', 'E', 'F', 'G'], ['J', 'K']],
              startRow: 20,
              endRow: 25,
              exitRows: [20],
            ),
            CabinSection(
              name: 'Economy',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F', 'G'], ['H', 'J', 'K']],
              startRow: 30,
              endRow: 54,
              exitRows: [30, 42],
              wingRange: (33, 47),
            ),
          ],
        ),
        CabinDeck(
          name: 'Upper Deck',
          sections: [
            CabinSection(name: 'Business', blocks: [['A', 'B'], ['J', 'K']], startRow: 60, endRow: 70, exitRows: [64]),
          ],
        ),
      ],
    );
  }

  if (hasAny(['B77W', 'B772', 'B773', 'B77L', '777', '77X'])) {
    return const SeatMapSpec(
      label: 'Boeing 777',
      family: 'Widebody Twin',
      approxSeats: 368,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(name: 'Business', blocks: [['A'], ['D', 'G'], ['K']], startRow: 1, endRow: 10),
            CabinSection(
              name: 'Premium Economy',
              blocks: [['A', 'B'], ['D', 'E', 'F', 'G'], ['J', 'K']],
              startRow: 14,
              endRow: 18,
              exitRows: [14],
            ),
            CabinSection(
              name: 'Economy',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F', 'G'], ['H', 'J', 'K']],
              startRow: 21,
              endRow: 46,
              exitRows: [21, 34],
              wingRange: (24, 38),
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['A359', 'A35K', 'A350', 'B788', 'B789', 'B78X', '787', 'DREAMLINER'])) {
    return SeatMapSpec(
      label: raw.contains('35') ? 'Airbus A350' : 'Boeing 787 Dreamliner',
      family: 'Widebody Composite Twin',
      approxSeats: 300,
      decks: const [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(name: 'Business', blocks: [['A'], ['D', 'G'], ['K']], startRow: 1, endRow: 9),
            CabinSection(
              name: 'Premium Economy',
              blocks: [['A', 'B'], ['D', 'E', 'G'], ['J', 'K']],
              startRow: 15,
              endRow: 19,
              exitRows: [15],
            ),
            CabinSection(
              name: 'Economy',
              blocks: [['A', 'B', 'C'], ['D', 'E', 'F'], ['G', 'H', 'J']],
              startRow: 22,
              endRow: 44,
              exitRows: [22, 33],
              wingRange: (25, 37),
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['A332', 'A333', 'A338', 'A339', 'A330', 'A343', 'A346', 'A340', 'A306'])) {
    return const SeatMapSpec(
      label: 'Airbus A330 / A340',
      family: 'Widebody',
      approxSeats: 277,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(name: 'Business', blocks: [['A'], ['D', 'G'], ['K']], startRow: 1, endRow: 8),
            CabinSection(
              name: 'Premium Economy',
              blocks: [['A', 'B'], ['D', 'E', 'G'], ['J', 'K']],
              startRow: 11,
              endRow: 14,
              exitRows: [11],
            ),
            CabinSection(
              name: 'Economy',
              blocks: [['A', 'C'], ['D', 'E', 'F', 'G'], ['H', 'K']],
              startRow: 17,
              endRow: 40,
              exitRows: [17, 29],
              wingRange: (20, 32),
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['B763', 'B764', '767'])) {
    return const SeatMapSpec(
      label: 'Boeing 767',
      family: 'Mid-Widebody Twin',
      approxSeats: 224,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(name: 'Business', blocks: [['A'], ['D', 'F'], ['K']], startRow: 1, endRow: 7),
            CabinSection(
              name: 'Economy',
              blocks: [['A', 'B'], ['C', 'D', 'E'], ['F', 'G']],
              startRow: 16,
              endRow: 39,
              exitRows: [16, 21],
              wingRange: (19, 30),
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['BCS1', 'BCS3', 'A220', '220'])) {
    return const SeatMapSpec(
      label: 'Airbus A220',
      family: 'Regional Narrowbody',
      approxSeats: 130,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(name: 'Business', blocks: [['A', 'C'], ['D', 'F']], startRow: 1, endRow: 3),
            CabinSection(
              name: 'Economy',
              blocks: [['A', 'B'], ['D', 'E', 'F']],
              startRow: 6,
              endRow: 28,
              exitRows: [16, 17],
              wingRange: (13, 21),
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny([
    'E170', 'E175', 'E190', 'E195', 'E75L', 'E290', 'E295', 'EMBRAER',
    'CRJ2', 'CRJ7', 'CRJ9', 'CRJX', 'CRJ', 'AT72', 'AT75', 'AT76', 'ATR',
    'DH8D', 'DHC8', 'DASH',
  ])) {
    return const SeatMapSpec(
      label: 'Regional Jet / Turboprop',
      family: 'Regional 2-2',
      approxSeats: 84,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(name: 'First / Forward', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 3),
            CabinSection(
              name: 'Economy',
              blocks: [['A', 'B'], ['C', 'D']],
              startRow: 5,
              endRow: 22,
              exitRows: [11, 12],
              wingRange: (9, 15),
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['GLF', 'G650', 'G550', 'CL3', 'CL6', 'C56', 'C68', 'FA7', 'FA8', 'LJ', 'E55', 'PC12', 'TBM', 'BIZ', 'GULF', 'CITATION', 'GLOBAL', 'LEAR'])) {
    return const SeatMapSpec(
      label: 'Business Jet',
      family: 'Executive 1-1',
      approxSeats: 14,
      decks: [
        CabinDeck(
          name: 'Main Cabin',
          sections: [
            CabinSection(name: 'Club Suites', blocks: [['A'], ['B']], startRow: 1, endRow: 7, exitRows: [3]),
          ],
        ),
      ],
    );
  }

  if (hasAny(['C172', 'C182', 'C152', 'PA28', 'SR22', 'DA40', 'CESSNA', 'PIPER', 'CIRRUS'])) {
    return const SeatMapSpec(
      label: 'Light GA Aircraft',
      family: 'Compact 2-Seat Rows',
      approxSeats: 4,
      note: '4-seat trainer: pilot + co-pilot front row, 2 passenger seats rear.',
      decks: [
        CabinDeck(
          name: 'Cabin',
          sections: [
            CabinSection(
              name: 'Cockpit & Rear Bench',
              blocks: [['A', 'B']],
              startRow: 1,
              endRow: 2,
              seatBadges: {'1A': 'PLT', '1B': 'COP', '2A': 'PAX', '2B': 'PAX'},
            ),
          ],
        ),
      ],
    );
  }

  return const SeatMapSpec(
    label: 'Narrowbody Jet (A320 / B737)',
    family: 'Single-Aisle 3-3',
    approxSeats: 180,
    decks: [
      CabinDeck(
        name: 'Main Deck',
        sections: [
          CabinSection(name: 'Business / First', blocks: [['A', 'C'], ['D', 'F']], startRow: 1, endRow: 4),
          CabinSection(name: 'Economy Plus', blocks: [['A', 'B', 'C'], ['D', 'E', 'F']], startRow: 6, endRow: 10),
          CabinSection(
            name: 'Economy',
            blocks: [['A', 'B', 'C'], ['D', 'E', 'F']],
            startRow: 11,
            endRow: 30,
            exitRows: [12, 13],
            wingRange: (10, 19),
          ),
        ],
      ),
    ],
  );
}

/// Real-world train coach seating & berth layouts verified across global operators.
SeatMapSpec resolveTrainSeatMap(String? idOrName) {
  final raw = (idOrName ?? '').trim().toUpperCase();
  bool hasAny(List<String> keys) => keys.any((k) => raw == k || raw.contains(k));

  if (hasAny(['WAP7', 'WAP-7', 'WAP5', 'WAP-5', 'WAG12', 'WAG-12', 'WDP4', 'WDP-4', 'LOCO', 'LOCOMOTIVE'])) {
    return SeatMapSpec(
      label: idOrName?.isNotEmpty == true ? idOrName! : 'Electric / Diesel Locomotive',
      family: 'Dual-Cab Crew Layout',
      approxSeats: 4,
      mode: SeatMapMode.cab,
      note: 'No passenger seating — dual driver cabs (front & rear), each staffed by Loco Pilot (LP) and Assistant Loco Pilot (ALP).',
      decks: const [
        CabinDeck(
          name: 'Cab 1 (Front)',
          sections: [
            CabinSection(
              name: 'Driver Console',
              blocks: [['LP', 'ALP']],
              startRow: 1,
              endRow: 1,
              seatBadges: {'1LP': 'PILOT', '1ALP': 'ASST'},
              note: 'Forward traction control desk & cab signalling',
            ),
          ],
        ),
        CabinDeck(
          name: 'Cab 2 (Rear)',
          sections: [
            CabinSection(
              name: 'Driver Console',
              blocks: [['ALP', 'LP']],
              startRow: 1,
              endRow: 1,
              seatBadges: {'1LP': 'PILOT', '1ALP': 'ASST'},
              note: 'Mirrored rear driving cab',
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['METRO', 'DMRC', 'KMRL', 'BMRCL', 'CMRL', 'HMRL', 'MMRCL', 'JMRC', 'GMRC', 'AQUA LINE'])) {
    return SeatMapSpec(
      label: idOrName?.isNotEmpty == true ? idOrName! : 'Urban Metro Coach',
      family: 'Longitudinal Bench Seating',
      approxSeats: 44,
      mode: SeatMapMode.train,
      note: 'Sidewall longitudinal benches facing the wide standing aisle with 4 doors per side.',
      decks: const [
        CabinDeck(
          name: 'Standard Coach',
          sections: [
            CabinSection(
              name: 'Longitudinal Benches',
              blocks: [['L'], ['R']],
              startRow: 1,
              endRow: 22,
              exitRows: [4, 10, 16, 22],
              seatBadges: {'L': 'WALL', 'R': 'WALL'},
              note: 'Amber dividers indicate sliding doors · priority zone near coach ends',
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['SHINKANSEN', 'N700', 'BULLET'])) {
    return const SeatMapSpec(
      label: 'Shinkansen N700S',
      family: 'High-Speed Rail (3-2 / 2-2)',
      approxSeats: 85,
      mode: SeatMapMode.train,
      note: 'Ordinary Cars use 3-2 (A-B-C | D-E); Green Cars (1st Class) use wider 2-2 (A-B | C-D).',
      decks: [
        CabinDeck(
          name: 'Ordinary Car (3-2)',
          sections: [
            CabinSection(name: 'Standard Reserved', blocks: [['A', 'B', 'C'], ['D', 'E']], startRow: 1, endRow: 20),
          ],
        ),
        CabinDeck(
          name: 'Green Car (2-2)',
          sections: [
            CabinSection(name: 'First Class', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 17),
          ],
        ),
      ],
    );
  }

  if (hasAny(['EUROSTAR', 'E320', '374', 'VELARO'])) {
    return const SeatMapSpec(
      label: 'Eurostar e320 (Class 374)',
      family: 'High-Speed Rail (2-2 / 2-1)',
      approxSeats: 76,
      mode: SeatMapMode.train,
      note: 'Standard uses spacious 2-2 seating; Premier / Business upgrades to 2-1 with solo window seats.',
      decks: [
        CabinDeck(
          name: 'Standard (2-2)',
          sections: [
            CabinSection(name: 'Standard Coach', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 19),
          ],
        ),
        CabinDeck(
          name: 'Premier / Business (2-1)',
          sections: [
            CabinSection(name: 'Premier Coach', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 14),
          ],
        ),
      ],
    );
  }

  if (hasAny(['ICE', 'DEUTSCHE', '408'])) {
    return const SeatMapSpec(
      label: 'DB ICE 3neo / ICE 4',
      family: 'High-Speed Rail (2-2 / 2-1)',
      approxSeats: 76,
      mode: SeatMapMode.train,
      note: '2nd Class runs 2-2; 1st Class runs 2-1 with quiet zones.',
      decks: [
        CabinDeck(
          name: '2nd Class (2-2)',
          sections: [
            CabinSection(name: 'Standard Saloon', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 19),
          ],
        ),
        CabinDeck(
          name: '1st Class (2-1)',
          sections: [
            CabinSection(name: 'First Class', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 14),
          ],
        ),
      ],
    );
  }

  if (hasAny(['TGV', 'DUPLEX'])) {
    return const SeatMapSpec(
      label: 'TGV Duplex',
      family: 'Bi-Level High-Speed (2-2 / 2-1)',
      approxSeats: 96,
      mode: SeatMapMode.train,
      note: 'Bi-level French TGV: 2-2 in 2nd Class and 2-1 in 1st Class on both decks.',
      decks: [
        CabinDeck(name: 'Upper (2nd)', sections: [CabinSection(name: '2nd Class', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 15)]),
        CabinDeck(name: 'Lower (2nd)', sections: [CabinSection(name: '2nd Class', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 11)]),
        CabinDeck(name: 'Upper (1st)', sections: [CabinSection(name: '1st Class', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 12)]),
        CabinDeck(name: 'Lower (1st)', sections: [CabinSection(name: '1st Class', blocks: [['A'], ['C', 'D']], startRow: 1, endRow: 9)]),
      ],
    );
  }

  if (hasAny(['VANDE', 'TRAIN 18', '22436', '22439', '20901', '22223', '20607', '20661'])) {
    return const SeatMapSpec(
      label: 'Vande Bharat Express',
      family: 'Indian High-Speed EMU (3-2 / 2-2)',
      approxSeats: 78,
      mode: SeatMapMode.train,
      note: 'Chair Car (CC) runs 3-2 (~78 seats/coach); Executive (EC) runs 2-2 rotating seats (52 seats/coach).',
      decks: [
        CabinDeck(
          name: 'Chair Car (CC · 3-2)',
          sections: [
            CabinSection(
              name: 'AC Chair Car',
              blocks: [['A', 'B', 'C'], ['D', 'E']],
              startRow: 1,
              endRow: 16,
              seatBadges: {'A': 'WIN', 'C': 'AIS', 'D': 'AIS', 'E': 'WIN'},
            ),
          ],
        ),
        CabinDeck(
          name: 'Executive (EC · 2-2)',
          sections: [
            CabinSection(
              name: 'Executive Class',
              blocks: [['A', 'B'], ['C', 'D']],
              startRow: 1,
              endRow: 13,
              seatBadges: {'A': 'WIN', 'B': 'AIS', 'C': 'AIS', 'D': 'WIN'},
              note: '180° rotating seats facing direction of travel',
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['SHATABDI', 'TEJAS', 'GATIMAAN', '12002', '82501', '12050'])) {
    return SeatMapSpec(
      label: hasAny(['TEJAS', '82501']) ? 'Tejas Express' : 'Shatabdi Express',
      family: 'Indian LHB Chair Car (3-2 / 2-2)',
      approxSeats: 78,
      mode: SeatMapMode.train,
      note: 'Daytime AC intercity express: 3-2 Chair Car (CC) and 2-2 Executive Class (EC).',
      decks: const [
        CabinDeck(
          name: 'Chair Car (CC · 3-2)',
          sections: [
            CabinSection(name: 'AC Chair Car', blocks: [['A', 'B', 'C'], ['D', 'E']], startRow: 1, endRow: 16, seatBadges: {'A': 'WIN', 'E': 'WIN'}),
          ],
        ),
        CabinDeck(
          name: 'Executive (EC · 2-2)',
          sections: [
            CabinSection(name: 'Executive Class', blocks: [['A', 'B'], ['C', 'D']], startRow: 1, endRow: 14, seatBadges: {'A': 'WIN', 'D': 'WIN'}),
          ],
        ),
      ],
    );
  }

  return SeatMapSpec(
    label: idOrName?.isNotEmpty == true ? idOrName! : 'Indian Railways LHB Express',
    family: 'Sleeper / AC Coach Berths',
    approxSeats: 72,
    mode: SeatMapMode.train,
    note: 'Standard LHB bay cycle: 3AC (72 berths: LB/MB/UB + SL/SU), 2AC (52 berths), 1AC (Cabins/Coupes), Sleeper (80 berths).',
    decks: const [
      CabinDeck(
        name: 'AC 3-Tier (3A · 72)',
        sections: [
          CabinSection(
            name: '9 Bays × 8 Berths',
            blocks: [['LB1', 'MB1', 'UB1'], ['SL', 'SU']],
            startRow: 1,
            endRow: 9,
            seatBadges: {'LB1': 'LB', 'MB1': 'MB', 'UB1': 'UB', 'SL': 'SL', 'SU': 'SU'},
            note: 'Each row represents a bay stack + Side Lower / Side Upper',
          ),
        ],
      ),
      CabinDeck(
        name: 'AC 2-Tier (2A · 52)',
        sections: [
          CabinSection(
            name: '9 Bays × 6 Berths',
            blocks: [['LB', 'UB'], ['SL', 'SU']],
            startRow: 1,
            endRow: 9,
            seatBadges: {'LB': 'LOW', 'UB': 'UP', 'SL': 'SIDE L', 'SU': 'SIDE U'},
            note: 'No middle berth — extra headroom & curtains',
          ),
        ],
      ),
      CabinDeck(
        name: 'AC First (1A · 24)',
        sections: [
          CabinSection(
            name: 'Cabins & Coupes',
            blocks: [['L1', 'U1'], ['L2', 'U2']],
            startRow: 1,
            endRow: 6,
            seatBadges: {'L1': 'LOW', 'U1': 'UP', 'L2': 'LOW', 'U2': 'UP'},
            note: 'Lockable 4-berth Cabins & 2-berth Coupes',
          ),
        ],
      ),
      CabinDeck(
        name: 'Sleeper (SL · 80)',
        sections: [
          CabinSection(
            name: '10 Bays × 8 Berths',
            blocks: [['LB', 'MB', 'UB'], ['SL', 'SU']],
            startRow: 1,
            endRow: 10,
            seatBadges: {'LB': 'LB', 'MB': 'MB', 'UB': 'UB', 'SL': 'SL', 'SU': 'SU'},
            note: 'Non-AC overnight sleeper coach layout',
          ),
        ],
      ),
    ],
  );
}
