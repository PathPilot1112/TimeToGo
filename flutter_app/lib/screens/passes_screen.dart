import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../data/reference_data.dart';
import '../data/seat_maps.dart';
import '../models/models.dart';
import '../services/nearby_widget_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import '../utils/bcbp_parser.dart';
import '../utils/geo_utils.dart';

class PassesScreen extends StatefulWidget {
  final List<BoardingPass> passes;
  final WeatherService weatherService;
  final ValueChanged<BoardingPass> onAddPass;
  final ValueChanged<String> onDeletePass;
  final ValueChanged<String> onTrackCallsign;

  const PassesScreen({
    super.key,
    required this.passes,
    required this.weatherService,
    required this.onAddPass,
    required this.onDeletePass,
    required this.onTrackCallsign,
  });

  @override
  State<PassesScreen> createState() => _PassesScreenState();
}

class _PassesScreenState extends State<PassesScreen> {
  String? _selectedId;
  final _flightCtrl = TextEditingController();
  final _pnrCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _seatCtrl = TextEditingController();
  final _gateCtrl = TextEditingController();
  String _originIata = 'DEL';
  String _destIata = 'LHR';
  WeatherCurrent? _weather;
  String? _lastWeatherIcao;

  BoardingPass? get _activePass {
    if (widget.passes.isEmpty) return null;
    for (final p in widget.passes) {
      if (p.id == _selectedId) return p;
    }
    return widget.passes.first;
  }

  @override
  void initState() {
    super.initState();
    _loadWeather();
  }

  @override
  void dispose() {
    _flightCtrl.dispose();
    _pnrCtrl.dispose();
    _nameCtrl.dispose();
    _seatCtrl.dispose();
    _gateCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadWeather() async {
    final pass = _activePass;
    if (pass == null) return;
    final apt = airportByIata(pass.destIata);
    if (apt == null || apt.icao == _lastWeatherIcao) return;
    _lastWeatherIcao = apt.icao;
    final w = await widget.weatherService.fetchCurrent(apt.lat, apt.lon);
    if (!mounted) return;
    setState(() => _weather = w);
  }

  void _submitPass() {
    final flight = _flightCtrl.text.trim().toUpperCase();
    if (flight.isEmpty) return;
    final orig = airportByIata(_originIata) ?? kAirports.first;
    final dest = airportByIata(_destIata) ?? kAirports[2];
    final pnr = _pnrCtrl.text.trim().isEmpty
        ? 'TT${DateTime.now().millisecondsSinceEpoch % 9999}'
        : _pnrCtrl.text.trim().toUpperCase();

    final seat = _seatCtrl.text.trim().toUpperCase();
    final gate = _gateCtrl.text.trim().toUpperCase();
    final pax = _nameCtrl.text.trim().toUpperCase();

    final pass = BoardingPass(
      id: 'pass-${DateTime.now().millisecondsSinceEpoch}',
      pnr: pnr,
      callsign: flight.replaceAll(' ', ''),
      flightNumber: flight,
      airline: orig.country == dest.country ? 'Domestic Carrier' : 'International Carrier',
      passengerLastName: pax.isEmpty ? 'PASSENGER' : pax,
      originIata: orig.iata,
      originIcao: orig.icao,
      originCity: orig.city,
      destIata: dest.iata,
      destIcao: dest.icao,
      destCity: dest.city,
      terminal: '—',
      gate: gate.isEmpty ? '—' : gate,
      seat: seat.isEmpty ? '—' : seat,
      group: '—',
      arrivalTime: DateTime.now().add(const Duration(hours: 6, minutes: 30)),
      aircraftType: 'Commercial Flight',
      cabin: 'Economy / Main',
      carousel: '—',
    );
    widget.onAddPass(pass);
    setState(() {
      _selectedId = pass.id;
      _flightCtrl.clear();
      _pnrCtrl.clear();
      _nameCtrl.clear();
      _seatCtrl.clear();
      _gateCtrl.clear();
    });
    _loadWeather();
  }

  void _applyScannedBcbp(String raw) {
    final parsed = parseBcbp(raw);
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read boarding pass barcode.')),
      );
      return;
    }
    final orig = airportByIata(parsed.originIata);
    final dest = airportByIata(parsed.destIata);
    final pass = BoardingPass(
      id: 'pass-${DateTime.now().millisecondsSinceEpoch}',
      pnr: parsed.pnr,
      callsign: parsed.callsign,
      flightNumber: parsed.flightNumber,
      airline: parsed.carrierCode,
      passengerLastName: parsed.passengerLastName,
      originIata: orig?.iata ?? parsed.originIata,
      originIcao: orig?.icao ?? parsed.originIata,
      originCity: orig?.city ?? parsed.originIata,
      destIata: dest?.iata ?? parsed.destIata,
      destIcao: dest?.icao ?? parsed.destIata,
      destCity: dest?.city ?? parsed.destIata,
      terminal: '—',
      gate: '—',
      seat: parsed.seat,
      group: '—',
      arrivalTime: DateTime.now().add(const Duration(hours: 4)),
      aircraftType: 'Scanned Boarding Pass',
      cabin: parsed.cabin,
      carousel: 'Check screens',
    );
    widget.onAddPass(pass);
    setState(() => _selectedId = pass.id);
    _loadWeather();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added ${pass.flightNumber} (${pass.originIata} → ${pass.destIata})')),
    );
  }

  Future<void> _openScannerSheet() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TimeToGoColors.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _BcbpScannerSheet(),
    );
    if (result != null && result.trim().isNotEmpty && mounted) {
      _applyScannedBcbp(result);
    }
  }

  Future<void> _openQuickSeatPicker() async {
    final seat = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF121212),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _QuickSeatPicker(
        initialSeat: _seatCtrl.text.trim(),
        initialType: _activePass?.aircraftType ?? 'A320',
      ),
    );
    if (seat != null && mounted) {
      setState(() => _seatCtrl.text = seat);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pass = _activePass;
    final destApt = pass != null ? airportByIata(pass.destIata) : null;
    final isWide = MediaQuery.of(context).size.width >= 920;

    final etaSec = pass != null
        ? pass.arrivalTime.difference(DateTime.now()).inSeconds
        : 0;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Boarding Pass & Arrival Hub', style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  const Text(
                    'Store passes on-device for QR display, live Open-Meteo weather, seat picking, and radar tracking.',
                    style: TextStyle(fontSize: 13, color: TimeToGoColors.slateMuted),
                  ),
                ],
              ),
            ),
            if (isWide)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: TimeToGoColors.royalBlue,
                  shape: const StadiumBorder(),
                ),
                onPressed: _openScannerSheet,
                icon: const Icon(Icons.qr_code_scanner, size: 16),
                label: const Text('Scan Pass'),
              ),
          ],
        ),
        const SizedBox(height: 20),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: _buildEntryCard()),
              const SizedBox(width: 20),
              Expanded(
                flex: 7,
                child: pass != null ? _buildPassCard(pass) : _buildEmptyPassCard(),
              ),
            ],
          )
        else ...[
          if (pass != null) _buildPassCard(pass) else _buildEmptyPassCard(),
          const SizedBox(height: 16),
          _buildEntryCard(),
        ],
        if (widget.passes.length > 1) ...[
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.passes.map((p) {
              final active = pass?.id == p.id;
              return ChoiceChip(
                label: Text(
                  '${p.flightNumber}  ${p.originIata} → ${p.destIata}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : const Color(0xFF1F2937),
                  ),
                ),
                selected: active,
                selectedColor: const Color(0xFF374151),
                backgroundColor: const Color(0xFFE5E7EB),
                side: BorderSide(color: active ? const Color(0xFF1F2937) : const Color(0xFF9CA3AF)),
                onSelected: (_) {
                  setState(() => _selectedId = p.id);
                  _loadWeather();
                },
              );
            }).toList(),
          ),
        ],
        if (pass != null) ...[
          const SizedBox(height: 24),
          const Text('Live Arrival Widgets', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              _widgetCard(
                title: 'Estimated ETA',
                value: etaSec > 0 ? formatDurationSec(etaSec) : 'Landed',
                subtitle: 'To ${pass.destCity} (${pass.destIata})',
                primary: true,
                icon: Icons.flight_land,
              ),
              _widgetCard(
                title: 'Baggage Claim',
                value: pass.carousel,
                subtitle: 'Check airport screens on arrival',
                icon: Icons.luggage,
              ),
              _widgetCard(
                title: '${destApt?.city ?? pass.destIata} Weather',
                value: _weather != null ? '${_weather!.temperatureC.round()}°C' : 'Loading…',
                subtitle: _weather != null
                    ? '${weatherCodeLabel(_weather!.weatherCode)} · ${_weather!.windSpeedKn.round()} kts'
                    : 'Fetching destination weather',
                icon: Icons.wb_cloudy_outlined,
              ),
              _widgetCard(
                title: 'Express Rail',
                value: destApt != null ? '${destApt.railMinutes} min' : '—',
                subtitle: destApt?.expressRail ?? 'City transit',
                icon: Icons.train,
              ),
            ],
          ),
          const SizedBox(height: 26),
          _buildLiveActivityShowcase(pass, etaSec),
          const SizedBox(height: 22),
          _buildEditorialCard(pass),
        ],
      ],
    );
  }

  Widget _buildEntryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: TimeToGoColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: TimeToGoColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Quick Pass Entry', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                onPressed: _openScannerSheet,
                icon: const Icon(Icons.qr_code_scanner, size: 16),
                label: const Text('Scan Pass', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _field(_flightCtrl, 'Flight / Callsign', 'BAW286')),
              const SizedBox(width: 10),
              Expanded(child: _field(_pnrCtrl, 'Booking Ref (PNR)', 'XK94LP')),
            ],
          ),
          const SizedBox(height: 10),
          _field(_nameCtrl, 'Passenger Last Name', 'MORGAN'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _originIata,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Origin', border: OutlineInputBorder()),
                  items: kAirports
                      .map((a) => DropdownMenuItem(
                            value: a.iata,
                            child: Text(
                              '${a.iata} · ${a.city}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _originIata = v ?? _originIata),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _destIata,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Destination', border: OutlineInputBorder()),
                  items: kAirports
                      .map((a) => DropdownMenuItem(
                            value: a.iata,
                            child: Text(
                              '${a.iata} · ${a.city}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _destIata = v ?? _destIata),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _field(_seatCtrl, 'Seat', '14A')),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: 'Pick seat visually',
                onPressed: _openQuickSeatPicker,
                icon: const Icon(Icons.event_seat, color: TimeToGoColors.royalBlue, size: 19),
              ),
              const SizedBox(width: 6),
              Expanded(child: _field(_gateCtrl, 'Gate', 'B12')),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: TimeToGoColors.royalBlue,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _submitPass,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Boarding Pass', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  /// Upgraded TimeToGo Boarding Pass Poster Hero Card with bundled 3:4 artwork
  Widget _buildPassCard(BoardingPass pass) {
    final dayStr = '${pass.arrivalTime.day.toString().padLeft(2, '0')}/${pass.arrivalTime.month.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B4B98), Color(0xFF0F2E68), Color(0xFF0A1F4A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(color: Color(0x330A2656), blurRadius: 24, offset: Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 3 / 4,
                  child: Image.asset(
                    'assets/boarding_pass_poster.jpg',
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0A1F4A),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      '${pass.flightNumber} · GATE ${pass.gate}',
                      style: monoStyle(fontSize: 10.5, color: Colors.white),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xDD0A1F4A),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${pass.originIata} (${pass.originCity})', style: monoStyle(fontSize: 11, color: Colors.white)),
                        const Text('→', style: TextStyle(color: Color(0xFF93C5FD), fontWeight: FontWeight.w800)),
                        Text('${pass.destIata} (${pass.destCity})', style: monoStyle(fontSize: 11, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PAX: ${pass.passengerLastName}',
                style: monoStyle(fontSize: 10.5, color: Colors.white70),
              ),
              Text(
                pass.airline,
                style: const TextStyle(fontSize: 11, color: Color(0xFF93C5FD), fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const SizedBox(height: 14),
          // Tear line
          Row(
            children: [
              const Expanded(child: Divider(color: Colors.white30)),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text('PNR · ${pass.pnr}', style: monoStyle(fontSize: 9.5, color: Colors.white70)),
              ),
              const Expanded(child: Divider(color: Colors.white30)),
            ],
          ),
          const SizedBox(height: 14),
          // 3-column Date / Seat / Cabin
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                Expanded(child: _passDetailCenter('DATE', dayStr)),
                Container(width: 1, height: 32, color: Colors.white24),
                Expanded(child: _passDetailCenter('SEAT', pass.seat)),
                Container(width: 1, height: 32, color: Colors.white24),
                Expanded(child: _passDetailCenter('CABIN', pass.cabin)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: QrImageView(
                  data: '${pass.pnr}|${pass.callsign}|${pass.originIata}-${pass.destIata}|${pass.seat}',
                  size: 60,
                  eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TimeToGoColors.deepNavy),
                  dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: TimeToGoColors.deepNavy),
                ),
              ),
              Row(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF1B4B98),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => widget.onTrackCallsign(pass.callsign),
                    icon: const Icon(Icons.radar, size: 16),
                    label: const Text('Track on Radar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    color: Colors.white70,
                    onPressed: () => widget.onDeletePass(pass.id),
                    icon: const Icon(Icons.delete_outline, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiveActivityShowcase(BoardingPass pass, int etaSec) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF121212),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('LIVE ACTIVITY PREVIEW', style: TextStyle(fontSize: 10, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: Color(0xFFF59E0B))),
                  SizedBox(height: 2),
                  Text('Dynamic Island & Lock Screen', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.45)),
                ),
                child: Text('LIVE', style: monoStyle(fontSize: 10.5, color: const Color(0xFFF59E0B))),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0xFFF59E0B), width: 1.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(pass.originIata, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('→', style: TextStyle(color: Colors.white38, fontSize: 20)),
                        ),
                        Text(pass.destIata, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('FLIGHT', style: TextStyle(fontSize: 9, color: Color(0xFFF59E0B), fontWeight: FontWeight.w700)),
                        Text(pass.flightNumber, style: monoStyle(fontSize: 13, color: Colors.white)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      etaSec > 0 ? 'Arrive in ${formatDurationSec(etaSec)}' : 'Arrived',
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withOpacity(0.18),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.greenAccent.withOpacity(0.45)),
                      ),
                      child: Text('Seat ${pass.seat}', style: monoStyle(fontSize: 10.5, color: Colors.greenAccent)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: const LinearProgressIndicator(
                    value: 0.62,
                    minHeight: 8,
                    backgroundColor: Colors.white12,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorialCard(BoardingPass pass) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF6C945),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFCA8A04).withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('ANDROID FLIGHT WIDGET', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF0B1F4D), letterSpacing: 1.1)),
              Text('HOME & LOCK SCREEN', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF0B1F4D))),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Image.asset(
                'assets/widget_alert_editorial.jpg',
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0B1F4D),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Icon(Icons.widgets_outlined, color: Color(0xFFF6C945), size: 22),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Live nearby takeoff & landing alerts on your home or lock screen. Updates automatically with Radar & via the widget refresh button.',
                    style: TextStyle(color: Colors.white, fontSize: 11.5, height: 1.35),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () async {
                    final ok = await NearbyWidgetService().requestPinWidget();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'Confirm on your Android home screen to pin TimeToGo Nearby Flights.'
                              : 'Long-press your home or lock screen → Widgets → TimeToGo Nearby Flights.',
                        ),
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF6C945),
                    foregroundColor: const Color(0xFF0B1F4D),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Pin', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPassCard() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: TimeToGoColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: TimeToGoColors.outline),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: TimeToGoColors.containerBlue,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.confirmation_number_outlined, color: TimeToGoColors.royalBlue, size: 26),
          ),
          const SizedBox(height: 12),
          const Text('No saved boarding passes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text(
            'Scan your airline barcode or enter your flight details to generate a digital pass and live destination weather.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: TimeToGoColors.slateMuted),
          ),
        ],
      ),
    );
  }

  Widget _passDetailCenter(String label, String val) => Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.white60, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(val, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white), overflow: TextOverflow.ellipsis),
        ],
      );

  Widget _field(TextEditingController c, String label, String hint) => TextField(
        controller: c,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

  Widget _widgetCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    bool primary = false,
  }) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: primary ? TimeToGoColors.royalBlue : TimeToGoColors.pureWhite,
        borderRadius: BorderRadius.circular(22),
        border: primary ? null : Border.all(color: TimeToGoColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: primary ? Colors.white70 : TimeToGoColors.slateMuted)),
              Icon(icon, size: 18, color: primary ? Colors.white : TimeToGoColors.royalBlue),
            ],
          ),
          const SizedBox(height: 16),
          Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: primary ? Colors.white : TimeToGoColors.ink)),
          const SizedBox(height: 2),
          Text(subtitle, style: TextStyle(fontSize: 12, color: primary ? Colors.white70 : TimeToGoColors.slateMuted), overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _QuickSeatPicker extends StatefulWidget {
  final String initialSeat;
  final String initialType;
  const _QuickSeatPicker({required this.initialSeat, this.initialType = 'A320'});

  @override
  State<_QuickSeatPicker> createState() => _QuickSeatPickerState();
}

class _QuickSeatPickerState extends State<_QuickSeatPicker> {
  static const _types = ['A320', 'B738', 'A333', 'A359', 'B789', 'B77W', 'A388', 'B748', 'E190'];
  late String _selectedType = widget.initialType.isNotEmpty ? widget.initialType.toUpperCase() : 'A320';
  late String _seat = widget.initialSeat.isNotEmpty ? widget.initialSeat : '14A';

  @override
  Widget build(BuildContext context) {
    final spec = resolveSeatMap(_selectedType);
    final deck = spec.decks.first;
    final sec = deck.sections.last;
    final cols = sec.blocks.expand((b) => b).toList();
    final rowsToShow = sec.rowCount.clamp(1, 10);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Select Boarding Pass Seat', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                    Text('${spec.label} · ${sec.layoutCode}', style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11.5)),
                  ],
                ),
              ),
              IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close, color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _types.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, idx) {
                final code = _types[idx];
                final active = _selectedType.contains(code);
                return ChoiceChip(
                  label: Text(
                    code,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: active ? const Color(0xFF111827) : Colors.white),
                  ),
                  selected: active,
                  selectedColor: const Color(0xFFE5E7EB),
                  backgroundColor: const Color(0xFF374151),
                  checkmarkColor: const Color(0xFF111827),
                  side: const BorderSide(color: Color(0xFF6B7280)),
                  onSelected: (_) => setState(() => _selectedType = code),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int r = 0; r < rowsToShow; r++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: Text('${sec.startRow + r}', style: monoStyle(fontSize: 10, color: const Color(0xFF9CA3AF))),
                        ),
                        for (int bi = 0; bi < sec.blocks.length; bi++) ...[
                          if (bi > 0) const SizedBox(width: 12),
                          for (final letter in sec.blocks[bi])
                            Builder(builder: (_) {
                              final id = '${sec.startRow + r}$letter';
                              final booked = ((sec.startRow + r) * 5 + cols.indexOf(letter) * 3) % 4 == 0;
                              final sel = _seat == id;
                              return InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: booked ? null : () => setState(() => _seat = id),
                                child: Container(
                                  width: sec.seatsPerRow >= 9 ? 26 : 32,
                                  height: 28,
                                  margin: const EdgeInsets.symmetric(horizontal: 2),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? Colors.white
                                        : booked
                                            ? const Color(0xFF4B5563)
                                            : const Color(0xFF6B7280),
                                    borderRadius: BorderRadius.circular(6),
                                    border: sel ? Border.all(color: const Color(0xFF111827), width: 1.5) : null,
                                  ),
                                  child: Text(
                                    letter,
                                    style: monoStyle(fontSize: 10, color: sel ? const Color(0xFF111827) : Colors.white),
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
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF111827),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () => Navigator.of(context).pop(_seat),
              child: Text('Use Seat $_seat', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BcbpScannerSheet extends StatefulWidget {
  const _BcbpScannerSheet();

  @override
  State<_BcbpScannerSheet> createState() => _BcbpScannerSheetState();
}

class _BcbpScannerSheetState extends State<_BcbpScannerSheet> {
  final MobileScannerController _scannerCtrl = MobileScannerController(
    formats: const [
      BarcodeFormat.pdf417,
      BarcodeFormat.aztec,
      BarcodeFormat.qrCode,
      BarcodeFormat.dataMatrix,
    ],
  );
  final TextEditingController _pasteCtrl = TextEditingController();
  bool _handled = false;

  @override
  void dispose() {
    _scannerCtrl.dispose();
    _pasteCtrl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        _handled = true;
        Navigator.of(context).pop(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Scan Boarding Pass Barcode',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Text(
            'Point the camera at the PDF417, Aztec, or QR code on your ticket.',
            style: TextStyle(fontSize: 12, color: TimeToGoColors.slateMuted),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 220,
              child: MobileScanner(
                controller: _scannerCtrl,
                onDetect: _onDetect,
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _pasteCtrl,
            decoration: InputDecoration(
              labelText: 'Or paste boarding pass barcode text',
              hintText: 'Paste barcode text (starts with M1...)',
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: TimeToGoColors.royalBlue,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () {
              final text = _pasteCtrl.text.trim();
              if (text.isNotEmpty) Navigator.of(context).pop(text);
            },
            child: const Text('Decode & Auto-Add Pass'),
          ),
        ],
      ),
    );
  }
}
