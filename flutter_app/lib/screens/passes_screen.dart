import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../data/reference_data.dart';
import '../models/models.dart';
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
        Text('Boarding Pass & Arrival Hub', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        const Text(
          'Store passes on-device for QR display, live Open-Meteo weather, and radar tracking.',
          style: TextStyle(fontSize: 13, color: TimeToGoColors.slateMuted),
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
                label: Text('${p.flightNumber}  ${p.originIata} → ${p.destIata}'),
                selected: active,
                selectedColor: TimeToGoColors.containerBlue,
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
                  decoration: const InputDecoration(labelText: 'Origin', border: OutlineInputBorder()),
                  items: kAirports
                      .map((a) => DropdownMenuItem(value: a.iata, child: Text('${a.iata} · ${a.city}')))
                      .toList(),
                  onChanged: (v) => setState(() => _originIata = v ?? _originIata),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _destIata,
                  decoration: const InputDecoration(labelText: 'Destination', border: OutlineInputBorder()),
                  items: kAirports
                      .map((a) => DropdownMenuItem(value: a.iata, child: Text('${a.iata} · ${a.city}')))
                      .toList(),
                  onChanged: (v) => setState(() => _destIata = v ?? _destIata),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _field(_seatCtrl, 'Seat', 'Seat #')),
              const SizedBox(width: 10),
              Expanded(child: _field(_gateCtrl, 'Gate', 'Gate #')),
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

  Widget _buildPassCard(BoardingPass pass) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: TimeToGoColors.deepNavy,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: TimeToGoColors.royalBlue,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      pass.flightNumber,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${pass.airline} · ${pass.cabin}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
              Text('PNR: ${pass.pnr}', style: monoStyle(fontSize: 12, color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: const BoxDecoration(
              border: Border.symmetric(horizontal: BorderSide(color: Colors.white24)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pass.originIata, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text(pass.originCity, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ],
                ),
                Column(
                  children: [
                    const Icon(Icons.flight_land, color: TimeToGoColors.skyBlue, size: 26),
                    const SizedBox(height: 4),
                    Text(pass.callsign, style: monoStyle(fontSize: 11, color: Colors.white70)),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(pass.destIata, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700, color: Colors.white)),
                    Text(pass.destCity, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _passDetail('Terminal / Gate', '${pass.terminal} · ${pass.gate}')),
              Expanded(child: _passDetail('Seat', pass.seat)),
              Expanded(child: _passDetail('Passenger', pass.passengerLastName)),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: QrImageView(
                  data: '${pass.pnr}|${pass.callsign}|${pass.originIata}-${pass.destIata}|${pass.seat}',
                  size: 64,
                  eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TimeToGoColors.deepNavy),
                  dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: TimeToGoColors.deepNavy),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(pass.aircraftType, style: const TextStyle(fontSize: 12, color: Colors.white60)),
              Row(
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: TimeToGoColors.royalBlue,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => widget.onTrackCallsign(pass.callsign),
                    icon: const Icon(Icons.radar, size: 16),
                    label: const Text('Track on Radar', style: TextStyle(fontSize: 12)),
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

  Widget _passDetail(String label, String val) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
          const SizedBox(height: 2),
          Text(val, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white), overflow: TextOverflow.ellipsis),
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
