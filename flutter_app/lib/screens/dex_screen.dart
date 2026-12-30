import 'package:flutter/material.dart';
import '../data/seat_maps.dart';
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

const List<String> _kAcCats = [
  'All',
  'Superjumbo',
  'Widebody',
  'Narrowbody',
  'Regional',
  'Military',
  'GA',
  'Helicopter',
];

const List<String> _kTrCats = [
  'All',
  'High-Speed EMU',
  'Express',
  'Locomotive',
  'Metro',
];

class DexScreen extends StatefulWidget {
  final Set<String> spottedTypes;
  final int spottedRegCount;
  final ValueChanged<String>? onTrackType;

  const DexScreen({
    super.key,
    required this.spottedTypes,
    required this.spottedRegCount,
    this.onTrackType,
  });

  @override
  State<DexScreen> createState() => _DexScreenState();
}

class _DexScreenState extends State<DexScreen> {
  final LokoService _loko = LokoService();
  int _mode = 0; // 0 = Aircraft, 1 = Trains
  String _query = '';
  String _acCat = 'All';
  String _trCat = 'All';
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

  void _openSeatingPlan(_AircraftDexItem aircraft) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF121212),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (_) => _SeatingPlanModal(
        aircraftName: aircraft.name,
        typeCode: aircraft.codes.isNotEmpty ? aircraft.codes.first : aircraft.name,
      ),
    );
  }

  void _showMobileDetail({
    _AircraftDexItem? ac,
    _TrainDexItem? tr,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TimeToGoColors.porcelain,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        minChildSize: 0.5,
        builder: (_, ctrl) => ac != null
            ? _buildAircraftDetail(ac, scrollCtrl: ctrl)
            : _buildTrainDetail(tr!, scrollCtrl: ctrl),
      ),
    );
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

  Widget _buildAircraftDetail(_AircraftDexItem item, {ScrollController? scrollCtrl}) {
    return ListView(
      controller: scrollCtrl,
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
        const SizedBox(height: 16),
        if (widget.onTrackType != null) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: TimeToGoColors.royalBlue,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () {
              if (scrollCtrl != null) Navigator.of(context).pop();
              widget.onTrackType!(item.codes.first);
            },
            icon: const Icon(Icons.radar, size: 17),
            label: Text('Look for ${item.codes.first} on Live Radar', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 10),
        ],
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: TimeToGoColors.deepNavy,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: () => _openSeatingPlan(item),
          icon: const Icon(Icons.event_seat, size: 17, color: Color(0xFF84CC16)),
          label: const Text(
            'Open Seating Plan & 3D Cabin',
            style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildTrainDetail(_TrainDexItem item, {ScrollController? scrollCtrl}) {
    return ListView(
      controller: scrollCtrl,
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

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    final q = _query.trim().toLowerCase();

    final acList = _kAircraftDex.where((e) {
      if (_acCat != 'All' && e.category != _acCat) return false;
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          e.codes.any((c) => c.toLowerCase().contains(q));
    }).toList();

    final trList = _kTrainDex.where((e) {
      if (_trCat != 'All' && e.category != _trCat) return false;
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          e.country.toLowerCase().contains(q);
    }).toList();

    final activeCount = _mode == 0 ? acList.length : trList.length;
    final safeIdx = activeCount == 0 ? 0 : _selectedIndex.clamp(0, activeCount - 1);
    final unlocked = _kAircraftDex.where((e) => e.codes.any((c) => widget.spottedTypes.contains(c))).length;
    final cats = _mode == 0 ? _kAcCats : _kTrCats;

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
                          ? '$unlocked/${_kAircraftDex.length} spotted · Tap any plane for 3D Cabin & Seat Map'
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
        SizedBox(
          height: 40,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final cat = cats[idx];
              final selected = (_mode == 0 ? _acCat : _trCat) == cat;
              return ChoiceChip(
                label: Text(
                  cat,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? Colors.white : const Color(0xFF1F2937),
                  ),
                ),
                selected: selected,
                selectedColor: const Color(0xFF374151),
                backgroundColor: const Color(0xFFE5E7EB),
                checkmarkColor: Colors.white,
                side: BorderSide(
                  color: selected ? const Color(0xFF1F2937) : const Color(0xFF9CA3AF),
                ),
                onSelected: (_) => setState(() {
                  if (_mode == 0) {
                    _acCat = cat;
                  } else {
                    _trCat = cat;
                  }
                  _selectedIndex = 0;
                }),
              );
            },
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 260,
              mainAxisExtent: 192,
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
                  onTap: () {
                    setState(() => _selectedIndex = i);
                    if (!isWide) _showMobileDetail(ac: item);
                  },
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
                                  color: TimeToGoColors.deepNavy.withOpacity(0.82),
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
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text('${item.category} · ${item.wingspan}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: TimeToGoColors.slateMuted)),
                                  ),
                                  const Icon(Icons.event_seat, size: 13, color: TimeToGoColors.royalBlue),
                                ],
                              ),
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
                  onTap: () {
                    setState(() {
                      _selectedIndex = i;
                      _lokoOutput = null;
                    });
                    if (!isWide) _showMobileDetail(tr: item);
                  },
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

    if (isWide) {
      final detailPane = _mode == 0 && acList.isNotEmpty
          ? _buildAircraftDetail(acList[safeIdx])
          : _mode == 1 && trList.isNotEmpty
              ? _buildTrainDetail(trList[safeIdx])
              : const SizedBox.shrink();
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

class _SeatingPlanModal extends StatefulWidget {
  final String aircraftName;
  final String typeCode;
  const _SeatingPlanModal({required this.aircraftName, required this.typeCode});

  @override
  State<_SeatingPlanModal> createState() => _SeatingPlanModalState();
}

class _SeatingPlanModalState extends State<_SeatingPlanModal> {
  late final SeatMapSpec _spec = resolveSeatMap(widget.typeCode);
  int _deckIndex = 0;
  int _sectionIndex = 0;
  String _selectedSeat = '';
  bool _showCabin3d = true;
  double _seatZoom = 1.0;
  final TextEditingController _moodCtrl = TextEditingController(text: 'Excited & Relaxed');

  @override
  void initState() {
    super.initState();
    _pickDefaultSeat();
  }

  void _pickDefaultSeat() {
    final deck = _spec.decks[_deckIndex.clamp(0, _spec.decks.length - 1)];
    final sec = deck.sections[_sectionIndex.clamp(0, deck.sections.length - 1)];
    final row = sec.startRow + (sec.rowCount > 2 ? 1 : 0);
    final letter = sec.blocks.first.first;
    _selectedSeat = '$row$letter';
  }

  @override
  void dispose() {
    _moodCtrl.dispose();
    super.dispose();
  }

  bool _isBooked(int row, int colIdx) => ((row * 11 + colIdx * 7 + _deckIndex * 5 + _sectionIndex * 3) % 5) == 0;

  @override
  Widget build(BuildContext context) {
    final deck = _spec.decks[_deckIndex.clamp(0, _spec.decks.length - 1)];
    final sec = deck.sections[_sectionIndex.clamp(0, deck.sections.length - 1)];
    final allSeatsInRow = sec.blocks.expand((b) => b).toList();
    final previewRows = sec.rowCount.clamp(1, 8);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      maxChildSize: 0.97,
      minChildSize: 0.6,
      builder: (context, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF1F242B),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: ListView(
          controller: scrollCtrl,
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF374151),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Icon(Icons.event_seat, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.typeCode.toUpperCase()} · ${_spec.family.toUpperCase()} · ~${_spec.approxSeats} SEATS',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: Color(0xFFD1D5DB)),
                      ),
                      Text(
                        widget.aircraftName,
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_spec.decks.length > 1) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (int d = 0; d < _spec.decks.length; d++)
                    ChoiceChip(
                      label: Text(
                        _spec.decks[d].name,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _deckIndex == d ? const Color(0xFF111827) : Colors.white,
                        ),
                      ),
                      selected: _deckIndex == d,
                      selectedColor: const Color(0xFFE5E7EB),
                      backgroundColor: const Color(0xFF374151),
                      checkmarkColor: const Color(0xFF111827),
                      side: const BorderSide(color: Color(0xFF6B7280)),
                      onSelected: (_) => setState(() {
                        _deckIndex = d;
                        _sectionIndex = 0;
                        _pickDefaultSeat();
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            // Cabin Section Tabs
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (int s = 0; s < deck.sections.length; s++)
                  ChoiceChip(
                    label: Text(
                      '${deck.sections[s].name} (${deck.sections[s].layoutCode})',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _sectionIndex == s ? const Color(0xFF111827) : const Color(0xFFE5E7EB),
                      ),
                    ),
                    selected: _sectionIndex == s,
                    selectedColor: const Color(0xFFD1D5DB),
                    backgroundColor: const Color(0xFF2D333C),
                    checkmarkColor: const Color(0xFF111827),
                    side: const BorderSide(color: Color(0xFF6B7280)),
                    onSelected: (_) => setState(() {
                      _sectionIndex = s;
                      _pickDefaultSeat();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // Toggle 3D Cabin View
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _showCabin3d = !_showCabin3d),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A3038),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(color: const Color(0xFF4B5563), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.view_in_ar, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('3D Cabin Preview · ${sec.layoutCode}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                          Text('Rows ${sec.startRow}–${sec.endRow} · Selected $_selectedSeat', style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF374151),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(
                        _showCabin3d ? 'Hide 3D' : 'Show 3D',
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showCabin3d) ...[
              const SizedBox(height: 10),
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: const Color(0xFF171A1F),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white12),
                ),
                clipBehavior: Clip.antiAlias,
                child: InteractiveViewer(
                  minScale: 0.65,
                  maxScale: 2.2,
                  child: Center(
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0014)
                        ..rotateX(-0.72)
                        ..rotateZ(0.32),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2D333C),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int r = 0; r < previewRows; r++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (int bi = 0; bi < sec.blocks.length; bi++) ...[
                                      if (bi > 0) const SizedBox(width: 10),
                                      for (int li = 0; li < sec.blocks[bi].length; li++)
                                        Builder(builder: (_) {
                                          final row = sec.startRow + r;
                                          final letter = sec.blocks[bi][li];
                                          final id = '$row$letter';
                                          final colIdx = allSeatsInRow.indexOf(letter);
                                          final booked = _isBooked(row, colIdx);
                                          final isSel = _selectedSeat == id;
                                          return GestureDetector(
                                            onTap: booked ? null : () => setState(() => _selectedSeat = id),
                                            child: Container(
                                              width: sec.seatsPerRow >= 9 ? 20 : 25,
                                              height: 19,
                                              margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: isSel
                                                    ? Colors.white
                                                    : booked
                                                        ? const Color(0xFF4B5563)
                                                        : const Color(0xFF6B7280),
                                                borderRadius: BorderRadius.circular(4),
                                                border: isSel ? Border.all(color: const Color(0xFF111827), width: 1.5) : null,
                                              ),
                                              child: Text(
                                                letter,
                                                style: TextStyle(
                                                  fontSize: 7,
                                                  fontWeight: FontWeight.w800,
                                                  color: isSel ? const Color(0xFF111827) : Colors.white,
                                                ),
                                              ),
                                            ),
                                          );
                                        }),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            // Zoom & Legend Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${deck.name} · ${sec.name}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                Row(
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Zoom out',
                      onPressed: () => setState(() => _seatZoom = (_seatZoom - 0.15).clamp(0.7, 1.8)),
                      icon: const Icon(Icons.zoom_out, color: Color(0xFFD1D5DB), size: 19),
                    ),
                    Text('${(_seatZoom * 100).round()}%', style: monoStyle(fontSize: 10.5, color: const Color(0xFFD1D5DB))),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Zoom in',
                      onPressed: () => setState(() => _seatZoom = (_seatZoom + 0.15).clamp(0.7, 1.8)),
                      icon: const Icon(Icons.zoom_in, color: Color(0xFFD1D5DB), size: 19),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _LegendDot(color: Color(0xFF4B5563), label: 'Occupied'),
                _LegendDot(color: Color(0xFF9CA3AF), label: 'Available'),
                _LegendDot(color: Colors.white, label: 'Selected'),
                _LegendDot(color: Color(0xFFF59E0B), label: 'Exit Row'),
              ],
            ),
            const SizedBox(height: 10),
            // Interactive Exact Per-Aircraft Seat Map
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF262B33),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white12),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Transform.scale(
                  scale: _seatZoom,
                  alignment: Alignment.topLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Column header row
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            const SizedBox(width: 28),
                            for (int bi = 0; bi < sec.blocks.length; bi++) ...[
                              if (bi > 0) const SizedBox(width: 14),
                              for (final letter in sec.blocks[bi])
                                SizedBox(
                                  width: sec.seatsPerRow >= 9 ? 28 : 34,
                                  child: Center(
                                    child: Text(letter, style: monoStyle(fontSize: 10.5, color: const Color(0xFFCBD5E1))),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                      for (int row = sec.startRow; row <= sec.endRow; row++) ...[
                        Builder(builder: (_) {
                          final isExit = sec.exitRows.contains(row);
                          final onWing = sec.wingRange != null && row >= sec.wingRange!.$1 && row <= sec.wingRange!.$2;
                          return Container(
                            margin: EdgeInsets.only(bottom: isExit ? 8 : 5),
                            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                            decoration: BoxDecoration(
                              border: Border(
                                left: BorderSide(color: onWing ? const Color(0xFF9CA3AF) : Colors.transparent, width: 3),
                                right: BorderSide(color: onWing ? const Color(0xFF9CA3AF) : Colors.transparent, width: 3),
                                top: isExit ? const BorderSide(color: Color(0xFFF59E0B), width: 1.5) : BorderSide.none,
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  child: Text(
                                    '$row',
                                    textAlign: TextAlign.right,
                                    style: monoStyle(
                                      fontSize: 10,
                                      color: isExit ? const Color(0xFFF59E0B) : const Color(0xFF9CA3AF),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                for (int bi = 0; bi < sec.blocks.length; bi++) ...[
                                  if (bi > 0) const SizedBox(width: 14),
                                  for (final letter in sec.blocks[bi])
                                    Builder(builder: (_) {
                                      final seatId = '$row$letter';
                                      final colIdx = allSeatsInRow.indexOf(letter);
                                      final booked = _isBooked(row, colIdx);
                                      final isSel = _selectedSeat == seatId;
                                      return GestureDetector(
                                        onTap: booked ? null : () => setState(() => _selectedSeat = seatId),
                                        child: Container(
                                          width: sec.seatsPerRow >= 9 ? 25 : 31,
                                          height: 26,
                                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: isSel
                                                ? Colors.white
                                                : booked
                                                    ? const Color(0xFF4B5563)
                                                    : const Color(0xFF9CA3AF),
                                            borderRadius: BorderRadius.circular(6),
                                            border: isSel
                                                ? Border.all(color: const Color(0xFF111827), width: 1.6)
                                                : isExit
                                                    ? Border.all(color: const Color(0xFFF59E0B), width: 0.9)
                                                    : null,
                                          ),
                                          child: Text(
                                            letter,
                                            style: monoStyle(
                                              fontSize: 9.5,
                                              color: isSel
                                                  ? const Color(0xFF111827)
                                                  : booked
                                                      ? const Color(0xFFD1D5DB)
                                                      : const Color(0xFF111827),
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                ],
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Confirm Footer
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF2D333C),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Selected Seat: $_selectedSeat · ${deck.name} (${sec.layoutCode})',
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _moodCtrl,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Window view / Aisle comfort',
                            hintStyle: const TextStyle(color: Colors.white38),
                            filled: true,
                            fillColor: const Color(0xFF1F242B),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(99),
                              borderSide: const BorderSide(color: Color(0xFF6B7280)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF111827),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                        ),
                        onPressed: () {
                          final mood = _moodCtrl.text.trim();
                          Navigator.of(context).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Seat $_selectedSeat (${sec.layoutCode}) saved for ${widget.aircraftName}${mood.isNotEmpty ? ' · "$mood"' : ''}'),
                            ),
                          );
                        },
                        child: const Text('Confirm', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Color(0xFFD1D5DB), fontSize: 10.5)),
      ],
    );
  }
}
