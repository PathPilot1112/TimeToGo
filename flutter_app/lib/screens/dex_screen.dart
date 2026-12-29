import 'package:flutter/material.dart';
import '../services/loko_service.dart';
import '../theme.dart';

class _AircraftDexItem {
  final String id;
  final List<String> codes;
  final String name;
  final String category;
  final String rarity;
  final String wingspan;
  final String cruise;
  final String range;
  final String ceiling;
  final String engines;
  final String capacity;
  final String wikiQuery;
  final String summary;

  const _AircraftDexItem({
    required this.id,
    required this.codes,
    required this.name,
    required this.category,
    required this.rarity,
    required this.wingspan,
    required this.cruise,
    required this.range,
    required this.ceiling,
    required this.engines,
    required this.capacity,
    required this.wikiQuery,
    required this.summary,
  });
}

class _TrainDexItem {
  final String id;
  final String name;
  final String operator;
  final String country;
  final String category;
  final String speed;
  final String traction;
  final String gauge;
  final String power;
  final String routes;
  final String? trainNo;
  final String wikiQuery;
  final String summary;

  const _TrainDexItem({
    required this.id,
    required this.name,
    required this.operator,
    required this.country,
    required this.category,
    required this.speed,
    required this.traction,
    required this.gauge,
    required this.power,
    required this.routes,
    this.trainNo,
    required this.wikiQuery,
    required this.summary,
  });
}

const List<_AircraftDexItem> _kAircraftDex = [
  _AircraftDexItem(
    id: 'a380',
    codes: ['A388', 'A380'],
    name: 'Airbus A380-800',
    category: 'Superjumbo',
    rarity: 'Iconic',
    wingspan: '79.8 m',
    cruise: '488 kts',
    range: '8,000 nm',
    ceiling: '43,000 ft',
    engines: '4× Trent 900 / GP7200',
    capacity: '525–853 pax',
    wikiQuery: 'Airbus A380-800 flying',
    summary: 'World’s largest passenger airliner featuring a full-length double deck and four massive underwing engines.',
  ),
  _AircraftDexItem(
    id: 'b748',
    codes: ['B748', 'B744', 'B742'],
    name: 'Boeing 747-8 Queen',
    category: 'Superjumbo',
    rarity: 'Iconic',
    wingspan: '68.4 m',
    cruise: '493 kts',
    range: '7,730 nm',
    ceiling: '43,100 ft',
    engines: '4× GEnx-2B67',
    capacity: '410–467 pax',
    wikiQuery: 'Boeing 747-8 Lufthansa',
    summary: 'Iconic upper-deck hump, raked wingtips, and four chevron turbofans serving flagship passenger and cargo lanes.',
  ),
  _AircraftDexItem(
    id: 'a359',
    codes: ['A359', 'A35K', 'A350'],
    name: 'Airbus A350 XWB',
    category: 'Widebody',
    rarity: 'Uncommon',
    wingspan: '64.8 m',
    cruise: '488 kts',
    range: '8,100 nm',
    ceiling: '43,100 ft',
    engines: '2× Trent XWB',
    capacity: '300–410 pax',
    wikiQuery: 'Airbus A350-900 cockpit',
    summary: 'Carbon-composite long-hauler famous for its dark cockpit mask and gracefully curved scimitar winglets.',
  ),
  _AircraftDexItem(
    id: 'b789',
    codes: ['B788', 'B789', 'B78X', 'B787'],
    name: 'Boeing 787 Dreamliner',
    category: 'Widebody',
    rarity: 'Common',
    wingspan: '60.1 m',
    cruise: '488 kts',
    range: '7,565 nm',
    ceiling: '43,000 ft',
    engines: '2× GEnx / Trent 1000',
    capacity: '248–336 pax',
    wikiQuery: 'Boeing 787-9 Dreamliner Air India',
    summary: 'Composite twinjet celebrated for dramatic upward wing flex, dimmable windows, and chevron engine nacelles.',
  ),
  _AircraftDexItem(
    id: 'b77w',
    codes: ['B77W', 'B772', 'B773'],
    name: 'Boeing 777-300ER',
    category: 'Widebody',
    rarity: 'Common',
    wingspan: '64.8 m',
    cruise: '490 kts',
    range: '7,370 nm',
    ceiling: '43,100 ft',
    engines: '2× GE90-115B',
    capacity: '365–396 pax',
    wikiQuery: 'Boeing 777-300ER aircraft',
    summary: 'Global twinjet workhorse powered by colossal GE90 turbofans with a flat blade-shaped tail cone.',
  ),
  _AircraftDexItem(
    id: 'a346',
    codes: ['A346', 'A343', 'A342'],
    name: 'Airbus A340-600',
    category: 'Widebody',
    rarity: 'Rare',
    wingspan: '63.5 m',
    cruise: '475 kts',
    range: '7,800 nm',
    ceiling: '41,450 ft',
    engines: '4× Trent 556',
    capacity: '320–380 pax',
    wikiQuery: 'Airbus A340-600 Lufthansa',
    summary: 'Slender 75.4 m four-engine jet that is increasingly rare in modern skies.',
  ),
  _AircraftDexItem(
    id: 'a21n',
    codes: ['A21N', 'A321', 'A20N', 'A320'],
    name: 'Airbus A321neo',
    category: 'Narrowbody',
    rarity: 'Common',
    wingspan: '35.8 m',
    cruise: '450 kts',
    range: '4,000 nm',
    ceiling: '39,800 ft',
    engines: '2× LEAP-1A / PW1100G',
    capacity: '180–244 pax',
    wikiQuery: 'Airbus A321neo IndiGo',
    summary: 'Dominant single-aisle jet connecting Indian domestic and medium-haul international routes.',
  ),
  _AircraftDexItem(
    id: 'b38m',
    codes: ['B38M', 'B39M', 'B738'],
    name: 'Boeing 737 MAX 8',
    category: 'Narrowbody',
    rarity: 'Common',
    wingspan: '35.9 m',
    cruise: '453 kts',
    range: '3,550 nm',
    ceiling: '41,000 ft',
    engines: '2× CFM LEAP-1B',
    capacity: '162–210 pax',
    wikiQuery: 'Boeing 737 MAX 8',
    summary: 'Modern Boeing single-aisle marked by split-tip AT winglets and scalloped engine cowls.',
  ),
  _AircraftDexItem(
    id: 'at76',
    codes: ['AT76', 'AT72', 'AT45'],
    name: 'ATR 72-600',
    category: 'Regional',
    rarity: 'Common',
    wingspan: '27.1 m',
    cruise: '275 kts',
    range: '825 nm',
    ceiling: '25,000 ft',
    engines: '2× PW127XT',
    capacity: '68–78 pax',
    wikiQuery: 'ATR 72-600 turboprop',
    summary: 'High-wing twin turboprop built for regional hops and mountain strips across India and Europe.',
  ),
  _AircraftDexItem(
    id: 'c17',
    codes: ['C17', 'C130', 'A400'],
    name: 'C-17 Globemaster III',
    category: 'Military',
    rarity: 'Rare',
    wingspan: '51.8 m',
    cruise: '450 kts',
    range: '2,420 nm',
    ceiling: '45,000 ft',
    engines: '4× F117-PW-100',
    capacity: '77.5 t cargo',
    wikiQuery: 'Boeing C-17 Globemaster Indian Air Force',
    summary: 'Strategic heavy airlifter with towering T-tail and rear cargo ramp used by USAF, RAF, and IAF.',
  ),
  _AircraftDexItem(
    id: 'eufi',
    codes: ['EUFI', 'TYPH', 'RFAL', 'F16', 'F35'],
    name: 'Eurofighter Typhoon',
    category: 'Military',
    rarity: 'Iconic',
    wingspan: '10.95 m',
    cruise: '970 kts',
    range: '1,565 nm',
    ceiling: '55,000 ft',
    engines: '2× EJ200',
    capacity: '1–2 crew',
    wikiQuery: 'Eurofighter Typhoon flying',
    summary: 'Agile delta-wing canard fighter capable of Mach 2.0 sprints and supersonic supercruise.',
  ),
  _AircraftDexItem(
    id: 'c172',
    codes: ['C172', 'C152', 'PA28', 'SR22'],
    name: 'Cessna 172 Skyhawk',
    category: 'GA',
    rarity: 'Common',
    wingspan: '11.0 m',
    cruise: '122 kts',
    range: '640 nm',
    ceiling: '14,000 ft',
    engines: '1× Lycoming IO-360',
    capacity: '4 seats',
    wikiQuery: 'Cessna 172 Skyhawk flying',
    summary: 'Most produced aircraft in history — high-wing trainer beloved by pilots worldwide.',
  ),
  _AircraftDexItem(
    id: 'r44',
    codes: ['R44', 'H135', 'H145', 'EC35', 'AW39'],
    name: 'Robinson R44 / Utility Heli',
    category: 'Helicopter',
    rarity: 'Uncommon',
    wingspan: '10.1 m rotor',
    cruise: '110 kts',
    range: '300 nm',
    ceiling: '14,000 ft',
    engines: '1× Lycoming IO-540',
    capacity: '4 seats',
    wikiQuery: 'Robinson R44 helicopter flying',
    summary: 'Agile four-seat light rotorcraft used for aerial surveys, charter hops, and training.',
  ),
];

const List<_TrainDexItem> _kTrainDex = [
  _TrainDexItem(
    id: 'vande-bharat',
    name: 'Vande Bharat Express',
    operator: 'Indian Railways',
    country: 'India',
    category: 'High-Speed EMU',
    speed: '160–180 km/h',
    traction: '25 kV AC EMU',
    gauge: '1,676 mm Broad',
    power: '11,200 kW',
    routes: 'NDLS–BSB, NDLS–SVDK, CSMT–MAO',
    trainNo: '22436',
    wikiQuery: 'Vande Bharat Express train India',
    summary: 'India’s flagship indigenous semi-high-speed trainset with aerodynamic nose and regenerative braking.',
  ),
  _TrainDexItem(
    id: 'rajdhani',
    name: 'Rajdhani Express',
    operator: 'Indian Railways',
    country: 'India',
    category: 'Express',
    speed: '130–140 km/h',
    traction: 'WAP-7 Electric',
    gauge: '1,676 mm Broad',
    power: '4,500 kW loco',
    routes: 'New Delhi to Mumbai, Howrah, Bengaluru',
    trainNo: '12951',
    wikiQuery: 'Mumbai Rajdhani Express LHB',
    summary: 'Premier overnight AC express connecting New Delhi with major Indian state capitals.',
  ),
  _TrainDexItem(
    id: 'shatabdi',
    name: 'Shatabdi Express',
    operator: 'Indian Railways',
    country: 'India',
    category: 'Express',
    speed: '130–150 km/h',
    traction: 'WAP-5 / WAP-7',
    gauge: '1,676 mm Broad',
    power: '4,000–4,500 kW',
    routes: 'NDLS–BPL, NDLS–CDG, SBC–MAS',
    trainNo: '12002',
    wikiQuery: 'Bhopal Shatabdi Express WAP-5',
    summary: 'High-priority daytime chair-car express network for same-day intercity travel.',
  ),
  _TrainDexItem(
    id: 'wap7',
    name: 'WAP-7 Locomotive',
    operator: 'Indian Railways',
    country: 'India',
    category: 'Locomotive',
    speed: '140 km/h',
    traction: '25 kV AC 3-Phase',
    gauge: '1,676 mm Broad',
    power: '6,120 hp',
    routes: 'Nationwide passenger trunk routes',
    wikiQuery: 'Indian Railways WAP-7 locomotive',
    summary: 'Workhorse electric passenger locomotive hauling Rajdhani, Shatabdi, and express fleets.',
  ),
  _TrainDexItem(
    id: 'wag12b',
    name: 'WAG-12B Twin Loco',
    operator: 'Indian Railways',
    country: 'India',
    category: 'Locomotive',
    speed: '120 km/h',
    traction: '25 kV AC Twin',
    gauge: '1,676 mm Broad',
    power: '12,000 hp',
    routes: 'Dedicated Freight Corridors',
    wikiQuery: 'Indian Railways WAG-12 locomotive',
    summary: 'India’s most powerful twin-section electric freight locomotive hauling 6,000-tonne rakes.',
  ),
  _TrainDexItem(
    id: 'delhi-metro',
    name: 'Delhi Metro (DMRC)',
    operator: 'DMRC',
    country: 'India',
    category: 'Metro',
    speed: '95–120 km/h',
    traction: '25 kV AC',
    gauge: 'Standard & Broad',
    power: '3-Phase EMU',
    routes: '12 lines · Airport Express to T3',
    wikiQuery: 'Delhi Metro Airport Express train',
    summary: 'India’s largest urban rail network linking Delhi NCR and IGI Airport Terminal 3.',
  ),
  _TrainDexItem(
    id: 'kochi-metro',
    name: 'Kochi Metro (KMRL)',
    operator: 'KMRL',
    country: 'India',
    category: 'Metro',
    speed: '80 km/h',
    traction: '750 V DC Third Rail',
    gauge: '1,435 mm Standard',
    power: 'Alstom Metropolis',
    routes: 'Aluva – Ernakulam – Thrippunithura',
    wikiQuery: 'Kochi Metro Alstom train',
    summary: 'Pioneer open-data Indian metro publishing official GTFS Static & Realtime feeds.',
  ),
  _TrainDexItem(
    id: 'eurostar-e320',
    name: 'Eurostar e320 (Class 374)',
    operator: 'Eurostar',
    country: 'UK / EU',
    category: 'High-Speed EMU',
    speed: '320 km/h',
    traction: 'Multi-voltage',
    gauge: '1,435 mm Standard',
    power: '16,000 kW',
    routes: 'London – Paris, Brussels, Amsterdam',
    wikiQuery: 'Eurostar Class 374 e320 train',
    summary: 'High-speed Velaro trainset linking St Pancras to mainland Europe via the Channel Tunnel.',
  ),
];

class DexScreen extends StatefulWidget {
  final Set<String> spottedTypes;
  final int spottedRegCount;

  const DexScreen({
    super.key,
    required this.spottedTypes,
    required this.spottedRegCount,
  });

  @override
  State<DexScreen> createState() => _DexScreenState();
}

class _DexScreenState extends State<DexScreen> {
  final LokoService _loko = LokoService();
  int _mode = 0; // 0 = Aircraft, 1 = Trains
  String _query = '';
  int _selectedIndex = 0;
  String? _lokoOutput;
  bool _lokoBusy = false;

  Future<void> _lookupTrain(String trainNo) async {
    setState(() {
      _lokoBusy = true;
      _lokoOutput = null;
    });
    try {
      final res = await _loko.liveStatusPretty(trainNo);
      if (mounted) setState(() => _lokoOutput = res);
    } catch (e) {
      if (mounted) setState(() => _lokoOutput = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _lokoBusy = false);
    }
  }

  Widget _wikiImage(String query, double height) {
    return FutureBuilder<WikimediaPhoto>(
      future: _loko.fetchPhoto(query),
      builder: (context, snap) {
        final url = snap.data?.url;
        if (url == null) {
          return Container(
            height: height,
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [TimeToGoColors.deepNavy, TimeToGoColors.royalBlue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(Icons.auto_awesome, color: Colors.white54, size: 32),
          );
        }
        return SizedBox(
          height: height,
          width: double.infinity,
          child: Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: TimeToGoColors.deepNavy,
              child: Icon(Icons.image_not_supported_outlined, color: Colors.white54),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    final q = _query.trim().toLowerCase();

    final acList = _kAircraftDex.where((e) {
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          e.codes.any((c) => c.toLowerCase().contains(q));
    }).toList();

    final trList = _kTrainDex.where((e) {
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          e.country.toLowerCase().contains(q);
    }).toList();

    final activeCount = _mode == 0 ? acList.length : trList.length;
    final safeIdx = activeCount == 0 ? 0 : _selectedIndex.clamp(0, activeCount - 1);
    final unlocked = _kAircraftDex.where((e) => e.codes.any((c) => widget.spottedTypes.contains(c))).length;

    final listPane = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Plane & Train Dex',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy),
                    ),
                    Text(
                      _mode == 0
                          ? '$unlocked/${_kAircraftDex.length} spotted live · ${widget.spottedRegCount} tails'
                          : 'Indian Railways, locomotives & metros',
                      style: const TextStyle(fontSize: 12, color: TimeToGoColors.slateMuted),
                    ),
                  ],
                ),
              ),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Planes')),
                  ButtonSegment(value: 1, label: Text('Trains')),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() {
                  _mode = s.first;
                  _selectedIndex = 0;
                  _lokoOutput = null;
                }),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: TextField(
            onChanged: (v) => setState(() {
              _query = v;
              _selectedIndex = 0;
            }),
            decoration: InputDecoration(
              hintText: _mode == 0 ? 'Search A380, 747, military, heli...' : 'Search Vande Bharat, WAP-7, Kochi...',
              prefixIcon: const Icon(Icons.search, size: 18),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 260,
              mainAxisExtent: 185,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: activeCount,
            itemBuilder: (context, i) {
              final selected = i == safeIdx;
              if (_mode == 0) {
                final item = acList[i];
                final spotted = item.codes.any((c) => widget.spottedTypes.contains(c));
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => _selectedIndex = i),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? TimeToGoColors.royalBlue : Colors.white,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            _wikiImage(item.wikiQuery, 118),
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: TimeToGoColors.deepNavy.withOpacity(0.8),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(item.codes.first, style: monoStyle(fontSize: 10, color: Colors.white)),
                              ),
                            ),
                            if (spotted)
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF059669),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: const Text('Spotted', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white)),
                                ),
                              ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                              Text('${item.category} · ${item.wingspan}', style: const TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              } else {
                final item = trList[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() {
                    _selectedIndex = i;
                    _lokoOutput = null;
                  }),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? TimeToGoColors.royalBlue : Colors.white,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _wikiImage(item.wikiQuery, 118),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                              Text('${item.country} · ${item.speed}', style: const TextStyle(fontSize: 11, color: TimeToGoColors.slateMuted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
            },
          ),
        ),
      ],
    );

    Widget detailPane = const SizedBox.shrink();
    if (_mode == 0 && acList.isNotEmpty) {
      final item = acList[safeIdx];
      detailPane = ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(24), child: _wikiImage(item.wikiQuery, 200)),
          const SizedBox(height: 14),
          Text('${item.codes.join(' · ')}  ·  ${item.rarity}', style: monoStyle(fontSize: 11, color: TimeToGoColors.royalBlue)),
          const SizedBox(height: 4),
          Text(item.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy)),
          const SizedBox(height: 8),
          Text(item.summary, style: const TextStyle(fontSize: 13.5, height: 1.45, color: TimeToGoColors.ink)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
            child: Wrap(
              spacing: 24,
              runSpacing: 14,
              children: [
                _spec('Wingspan', item.wingspan),
                _spec('Cruise', item.cruise),
                _spec('Range', item.range),
                _spec('Ceiling', item.ceiling),
                _spec('Engines', item.engines),
                _spec('Capacity', item.capacity),
              ],
            ),
          ),
        ],
      );
    } else if (_mode == 1 && trList.isNotEmpty) {
      final item = trList[safeIdx];
      detailPane = ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(24), child: _wikiImage(item.wikiQuery, 200)),
          const SizedBox(height: 14),
          Text('${item.operator} · ${item.country}', style: const TextStyle(fontSize: 12, color: TimeToGoColors.royalBlue, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(item.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: TimeToGoColors.deepNavy)),
          const SizedBox(height: 8),
          Text(item.summary, style: const TextStyle(fontSize: 13.5, height: 1.45, color: TimeToGoColors.ink)),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
            child: Wrap(
              spacing: 24,
              runSpacing: 14,
              children: [
                _spec('Top Speed', item.speed),
                _spec('Gauge', item.gauge),
                _spec('Traction', item.traction),
                _spec('Power', item.power),
                _spec('Routes', item.routes),
              ],
            ),
          ),
          if (item.trainNo != null) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: TimeToGoColors.deepNavy, shape: const StadiumBorder()),
              onPressed: _lokoBusy ? null : () => _lookupTrain(item.trainNo!),
              icon: const Icon(Icons.train, size: 16),
              label: Text(_lokoBusy ? 'Loading Loko live...' : 'Live Status (${item.trainNo}) · Train data by Loko'),
            ),
            if (_lokoOutput != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: Text(_lokoOutput!, style: monoStyle(fontSize: 10.5, fontWeight: FontWeight.w400)),
              ),
            ],
          ],
        ],
      );
    }

    if (isWide) {
      return Row(
        children: [
          Expanded(flex: 7, child: listPane),
          const VerticalDivider(width: 1, color: TimeToGoColors.outline),
          Expanded(flex: 5, child: Container(color: TimeToGoColors.porcelain, child: detailPane)),
        ],
      );
    }
    return listPane;
  }

  Widget _spec(String label, String value) {
    return SizedBox(
      width: 130,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10.5, color: TimeToGoColors.slateMuted)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: TimeToGoColors.deepNavy)),
        ],
      ),
    );
  }
}
