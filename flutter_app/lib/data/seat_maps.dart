/// Realistic per-aircraft seating layouts keyed by ICAO type designator.
class CabinDeck {
  final String name;
  final List<CabinSection> sections;

  const CabinDeck({required this.name, required this.sections});
}

class CabinSection {
  final String name;
  final List<List<String>> blocks; // e.g. [['A','B','C'], ['D','E','F','G'], ['H','J','K']]
  final int startRow;
  final int endRow;
  final List<int> exitRows;
  final (int, int)? wingRange;

  const CabinSection({
    required this.name,
    required this.blocks,
    required this.startRow,
    required this.endRow,
    this.exitRows = const [],
    this.wingRange,
  });

  String get layoutCode => blocks.map((b) => b.length).join('-');
  int get seatsPerRow => blocks.fold(0, (s, b) => s + b.length);
  int get rowCount => endRow - startRow + 1;
}

class SeatMapSpec {
  final String label;
  final String family;
  final int approxSeats;
  final List<CabinDeck> decks;

  const SeatMapSpec({
    required this.label,
    required this.family,
    required this.approxSeats,
    required this.decks,
  });
}

SeatMapSpec resolveSeatMap(String? typeCodeOrName) {
  final raw = (typeCodeOrName ?? '').trim().toUpperCase();

  bool hasAny(List<String> keys) => keys.any((k) => raw == k || raw.contains(k));

  if (hasAny(['A388', 'A380'])) {
    return const SeatMapSpec(
      label: 'Airbus A380-800',
      family: 'Super Jumbo (Dual Deck)',
      approxSeats: 516,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(
              name: 'First',
              blocks: [['A'], ['E', 'F'], ['K']],
              startRow: 1,
              endRow: 4,
            ),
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
            CabinSection(
              name: 'Business',
              blocks: [['A'], ['E', 'F'], ['K']],
              startRow: 6,
              endRow: 20,
            ),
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
            CabinSection(
              name: 'First / Nose',
              blocks: [['A'], ['D', 'E'], ['K']],
              startRow: 1,
              endRow: 5,
            ),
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
            CabinSection(
              name: 'Business',
              blocks: [['A', 'B'], ['J', 'K']],
              startRow: 60,
              endRow: 70,
              exitRows: [64],
            ),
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
            CabinSection(
              name: 'Business',
              blocks: [['A'], ['D', 'G'], ['K']],
              startRow: 1,
              endRow: 10,
            ),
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
    return const SeatMapSpec(
      label: raw.contains('35') ? 'Airbus A350' : 'Boeing 787 Dreamliner',
      family: 'Widebody Composite Twin',
      approxSeats: 300,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(
              name: 'Business',
              blocks: [['A'], ['D', 'G'], ['K']],
              startRow: 1,
              endRow: 9,
            ),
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
            CabinSection(
              name: 'Business',
              blocks: [['A'], ['D', 'G'], ['K']],
              startRow: 1,
              endRow: 8,
            ),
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
            CabinSection(
              name: 'Business',
              blocks: [['A'], ['D', 'F'], ['K']],
              startRow: 1,
              endRow: 7,
            ),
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
            CabinSection(
              name: 'Business',
              blocks: [['A', 'C'], ['D', 'F']],
              startRow: 1,
              endRow: 3,
            ),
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

  if (hasAny(['E170', 'E175', 'E190', 'E195', 'E75L', 'E290', 'E295', 'EMBRAER',
              'CRJ2', 'CRJ7', 'CRJ9', 'CRJX', 'CRJ', 'AT72', 'AT75', 'AT76', 'ATR',
              'DH8D', 'DHC8', 'DASH'])) {
    return const SeatMapSpec(
      label: 'Regional Jet / Turboprop',
      family: 'Regional 2-2',
      approxSeats: 84,
      decks: [
        CabinDeck(
          name: 'Main Deck',
          sections: [
            CabinSection(
              name: 'First / Forward',
              blocks: [['A'], ['C', 'D']],
              startRow: 1,
              endRow: 3,
            ),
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
            CabinSection(
              name: 'Club Suites',
              blocks: [['A'], ['B']],
              startRow: 1,
              endRow: 7,
              exitRows: [3],
            ),
          ],
        ),
      ],
    );
  }

  if (hasAny(['C172', 'C182', 'C152', 'PA28', 'SR22', 'CESSNA', 'PIPER', 'CIRRUS', 'H60', 'EC35', 'EC45', 'R44', 'AS50', 'S92', 'AW139', 'HELI'])) {
    return const SeatMapSpec(
      label: 'Light Aircraft / Helicopter',
      family: 'Compact 1-1',
      approxSeats: 4,
      decks: [
        CabinDeck(
          name: 'Cabin',
          sections: [
            CabinSection(
              name: 'Cockpit & Rear',
              blocks: [['A'], ['B']],
              startRow: 1,
              endRow: 2,
            ),
          ],
        ),
      ],
    );
  }

  // Standard Narrowbody (A320 family, B737 family, B757)
  return const SeatMapSpec(
    label: 'Narrowbody Jet (A320 / B737)',
    family: 'Single-Aisle 3-3',
    approxSeats: 180,
    decks: [
      CabinDeck(
        name: 'Main Deck',
        sections: [
          CabinSection(
            name: 'Business / First',
            blocks: [['A', 'C'], ['D', 'F']],
            startRow: 1,
            endRow: 4,
          ),
          CabinSection(
            name: 'Economy Plus',
            blocks: [['A', 'B', 'C'], ['D', 'E', 'F']],
            startRow: 6,
            endRow: 10,
          ),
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
