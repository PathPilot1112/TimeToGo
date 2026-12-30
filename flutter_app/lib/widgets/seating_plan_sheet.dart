import 'package:flutter/material.dart';
import '../data/seat_maps.dart';
import '../theme.dart';

class SeatingPlanSheet extends StatefulWidget {
  final String title;
  final String code;
  final bool isTrain;

  const SeatingPlanSheet({
    super.key,
    required this.title,
    required this.code,
    this.isTrain = false,
  });

  @override
  State<SeatingPlanSheet> createState() => _SeatingPlanSheetState();
}

class _SeatingPlanSheetState extends State<SeatingPlanSheet> {
  late final SeatMapSpec _spec = widget.isTrain
      ? resolveTrainSeatMap('${widget.title} ${widget.code}')
      : resolveSeatMap(widget.code.isNotEmpty ? widget.code : widget.title);

  int _deckIndex = 0;
  int _sectionIndex = 0;
  String _selectedSeat = '';
  bool _showCabin3d = true;
  double _seatZoom = 1.0;
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pickDefaultSeat();
  }

  void _pickDefaultSeat() {
    final deck = _spec.decks[_deckIndex.clamp(0, _spec.decks.length - 1)];
    final sec = deck.sections[_sectionIndex.clamp(0, deck.sections.length - 1)];
    final row = sec.startRow;
    final letter = sec.blocks.first.first;
    _selectedSeat = '$row$letter';
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  bool _isBooked(int row, int colIdx) {
    if (_spec.mode == SeatMapMode.fighter ||
        _spec.mode == SeatMapMode.helicopter ||
        _spec.mode == SeatMapMode.cargo ||
        _spec.mode == SeatMapMode.cab) {
      return false;
    }
    return ((row * 11 + colIdx * 7 + _deckIndex * 5 + _sectionIndex * 3) % 5) == 0;
  }

  IconData _headerIcon() {
    switch (_spec.mode) {
      case SeatMapMode.fighter:
        return Icons.gps_fixed;
      case SeatMapMode.helicopter:
        return Icons.air;
      case SeatMapMode.cargo:
        return Icons.shield_outlined;
      case SeatMapMode.cab:
        return Icons.engineering;
      case SeatMapMode.train:
        return Icons.train;
      case SeatMapMode.aircraft:
        return Icons.event_seat;
    }
  }

  String _frontIndicator() {
    switch (_spec.mode) {
      case SeatMapMode.fighter:
        return '▲ NOSE / RADOME · BUBBLE CANOPY ▲';
      case SeatMapMode.helicopter:
        return '▲ MAIN ROTOR · COCKPIT NOSE ▲';
      case SeatMapMode.cargo:
        return '▲ FLIGHT DECK · REAR RAMP AFT ▼';
      case SeatMapMode.cab:
        return '▲ WINDSHIELD / TRACK DIRECTION ▲';
      case SeatMapMode.train:
        return '▲ FRONT OF COACH / DIRECTION OF TRAVEL ▲';
      case SeatMapMode.aircraft:
        return '▲ NOSE / FLIGHT DECK ▲';
    }
  }

  @override
  Widget build(BuildContext context) {
    final deck = _spec.decks[_deckIndex.clamp(0, _spec.decks.length - 1)];
    final sec = deck.sections[_sectionIndex.clamp(0, deck.sections.length - 1)];
    final allSeatsInRow = sec.blocks.expand((b) => b).toList();
    final isSpecialSingleCrew =
        _spec.mode == SeatMapMode.fighter || _spec.mode == SeatMapMode.cab;
    final isWideCabin = sec.seatsPerRow >= 9;
    final isLabelWide = allSeatsInRow.any((l) => l.length > 1);
    final previewRows = sec.rowCount.clamp(1, 8);
    final unitLabel = _spec.mode == SeatMapMode.cab
        ? 'CREW'
        : _spec.mode == SeatMapMode.fighter
            ? 'SEAT(S)'
            : 'SEATS';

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
                  child: Icon(_headerIcon(), color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.code.isNotEmpty ? widget.code.toUpperCase() : (widget.isTrain ? 'TRAIN' : 'AIRCRAFT')} · ${_spec.family.toUpperCase()} · ~${_spec.approxSeats} $unitLabel',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: Color(0xFFD1D5DB)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        widget.title,
                        style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800, color: Colors.white),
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
            if ((_spec.note != null && _spec.note!.isNotEmpty) ||
                (sec.note != null && sec.note!.isNotEmpty)) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF2A3038),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Text(
                  [_spec.note, sec.note].where((e) => e != null && e.isNotEmpty).join(' '),
                  style: const TextStyle(color: Color(0xFFE5E7EB), fontSize: 11.5, height: 1.35),
                ),
              ),
            ],
            const SizedBox(height: 12),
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
            if (deck.sections.length > 1) ...[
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
            ],
            if (!isSpecialSingleCrew) ...[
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
                            Text('3D Preview · ${sec.layoutCode}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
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
                  height: 190,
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
                                                width: isWideCabin ? 20 : (isLabelWide ? 32 : 25),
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
              const SizedBox(height: 12),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${deck.name} · ${sec.name}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _seatZoom = (_seatZoom - 0.15).clamp(0.7, 1.8)),
                      icon: const Icon(Icons.zoom_out, color: Color(0xFFD1D5DB), size: 19),
                    ),
                    Text('${(_seatZoom * 100).round()}%', style: monoStyle(fontSize: 10.5, color: const Color(0xFFD1D5DB))),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _seatZoom = (_seatZoom + 0.15).clamp(0.7, 1.8)),
                      icon: const Icon(Icons.zoom_in, color: Color(0xFFD1D5DB), size: 19),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                if (!isSpecialSingleCrew &&
                    _spec.mode != SeatMapMode.helicopter &&
                    _spec.mode != SeatMapMode.cargo)
                  const _LegendDot(color: Color(0xFF4B5563), label: 'Occupied'),
                const _LegendDot(color: Color(0xFF9CA3AF), label: 'Available'),
                const _LegendDot(color: Colors.white, label: 'Selected'),
                if (sec.exitRows.isNotEmpty)
                  _LegendDot(
                    color: const Color(0xFFF59E0B),
                    label: _spec.mode == SeatMapMode.train ? 'Door' : 'Exit Row',
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF262B33),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                crossAxisAlignment: isSpecialSingleCrew ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Text(
                      _frontIndicator(),
                      style: monoStyle(fontSize: 9.5, color: const Color(0xFF9CA3AF)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (isSpecialSingleCrew)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F242B),
                        borderRadius: BorderRadius.circular(42),
                        border: Border.all(color: const Color(0xFF6B7280), width: 2),
                      ),
                      child: Column(
                        children: [
                          for (int row = sec.startRow; row <= sec.endRow; row++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final block in sec.blocks)
                                    for (final letter in block)
                                      Builder(builder: (_) {
                                        final id = '$row$letter';
                                        final badge = sec.badgeFor(row, letter);
                                        final sel = _selectedSeat == id;
                                        return GestureDetector(
                                          onTap: () => setState(() => _selectedSeat = id),
                                          child: Container(
                                            margin: const EdgeInsets.symmetric(horizontal: 6),
                                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                            decoration: BoxDecoration(
                                              color: sel ? Colors.white : const Color(0xFF374151),
                                              borderRadius: BorderRadius.circular(16),
                                              border: Border.all(color: sel ? Colors.white : const Color(0xFF9CA3AF), width: 1.8),
                                            ),
                                            child: Column(
                                              children: [
                                                Text(
                                                  badge ?? letter,
                                                  style: monoStyle(
                                                    fontSize: 13.5,
                                                    color: sel ? const Color(0xFF111827) : Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  _spec.mode == SeatMapMode.fighter
                                                      ? (row == 1 ? 'Front · Pilot' : 'Rear · WSO')
                                                      : 'Station $letter',
                                                  style: TextStyle(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: sel ? const Color(0xFF374151) : const Color(0xFFD1D5DB),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }),
                                ],
                              ),
                            ),
                        ],
                      ),
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Transform.scale(
                        scale: _seatZoom,
                        alignment: Alignment.topLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  const SizedBox(width: 28),
                                  for (int bi = 0; bi < sec.blocks.length; bi++) ...[
                                    if (bi > 0) const SizedBox(width: 16),
                                    for (final letter in sec.blocks[bi])
                                      SizedBox(
                                        width: isWideCabin ? 28 : (isLabelWide ? 48 : 34),
                                        child: Center(
                                          child: Text(letter, style: monoStyle(fontSize: 10, color: const Color(0xFFCBD5E1))),
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                            for (int row = sec.startRow; row <= sec.endRow; row++)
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
                                        if (bi > 0) const SizedBox(width: 16),
                                        for (final letter in sec.blocks[bi])
                                          Builder(builder: (_) {
                                            final seatId = '$row$letter';
                                            final colIdx = allSeatsInRow.indexOf(letter);
                                            final booked = _isBooked(row, colIdx);
                                            final isSel = _selectedSeat == seatId;
                                            final badge = sec.badgeFor(row, letter);
                                            return GestureDetector(
                                              onTap: booked ? null : () => setState(() => _selectedSeat = seatId),
                                              child: Container(
                                                width: isWideCabin ? 25 : (isLabelWide ? 45 : 31),
                                                constraints: const BoxConstraints(minHeight: 28),
                                                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                                padding: const EdgeInsets.symmetric(vertical: 3),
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
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      letter,
                                                      style: monoStyle(
                                                        fontSize: isLabelWide ? 8.5 : 9.5,
                                                        color: isSel
                                                            ? const Color(0xFF111827)
                                                            : booked
                                                                ? const Color(0xFFD1D5DB)
                                                                : const Color(0xFF111827),
                                                      ),
                                                    ),
                                                    if (badge != null && !isWideCabin)
                                                      Text(
                                                        badge,
                                                        style: TextStyle(
                                                          fontSize: 6.5,
                                                          fontWeight: FontWeight.w700,
                                                          color: isSel ? const Color(0xFF374151) : const Color(0xFF1F242B),
                                                        ),
                                                      ),
                                                  ],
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
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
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
                    'Selected: $_selectedSeat · ${deck.name} (${sec.layoutCode})',
                    style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _noteCtrl,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: _spec.mode == SeatMapMode.train
                                ? 'Window / lower berth note'
                                : 'Seat preference note',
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
                          final note = _noteCtrl.text.trim();
                          Navigator.of(context).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Saved $_selectedSeat (${sec.layoutCode}) for ${widget.title}${note.isNotEmpty ? ' · "$note"' : ''}',
                              ),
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
