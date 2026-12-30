import 'package:flutter/material.dart';

enum AircraftCategory {
  a380,
  quadHeavy,
  wideTwin,
  narrowJet,
  military,
  small,
  heli,
}

class AircraftMeta {
  final String icao24;
  final String? registration;
  final String? typeCode;
  final String? model;
  final String? owner;
  final String? operatorIcao;
  final String? photoUrl;
  final String? photoUrlAlt;
  final String? photographer;
  final String? photoLink;
  final String? specialLivery;

  const AircraftMeta({
    required this.icao24,
    this.registration,
    this.typeCode,
    this.model,
    this.owner,
    this.operatorIcao,
    this.photoUrl,
    this.photoUrlAlt,
    this.photographer,
    this.photoLink,
    this.specialLivery,
  });
}

class AircraftCategoryStyle {
  final String label;
  final double size;
  final Color color;

  const AircraftCategoryStyle({
    required this.label,
    required this.size,
    required this.color,
  });
}

const Map<AircraftCategory, AircraftCategoryStyle> kAircraftStyles = {
  AircraftCategory.a380: AircraftCategoryStyle(
    label: 'A380 Super',
    size: 36,
    color: Color(0xFF0B1F4D),
  ),
  AircraftCategory.quadHeavy: AircraftCategoryStyle(
    label: '4-Eng Heavy (747/A340)',
    size: 32,
    color: Color(0xFF0B1F4D),
  ),
  AircraftCategory.wideTwin: AircraftCategoryStyle(
    label: 'Wide-Body (A350/787/777)',
    size: 29,
    color: Color(0xFF0B1F4D),
  ),
  AircraftCategory.narrowJet: AircraftCategoryStyle(
    label: 'Airliner',
    size: 24,
    color: Color(0xFF0B1F4D),
  ),
  AircraftCategory.military: AircraftCategoryStyle(
    label: 'Military',
    size: 26,
    color: Color(0xFFB45309),
  ),
  AircraftCategory.small: AircraftCategoryStyle(
    label: 'Small / GA',
    size: 20,
    color: Color(0xFF334155),
  ),
  AircraftCategory.heli: AircraftCategoryStyle(
    label: 'Helicopter',
    size: 22,
    color: Color(0xFF0F766E),
  ),
};

const Set<String> _a380Types = {'A388', 'A380'};

const Set<String> _quadHeavyTypes = {
  'B741', 'B742', 'B743', 'B744', 'B748', 'B74S', 'B74R', 'BLCF',
  'A342', 'A343', 'A345', 'A346', 'IL96', 'IL76', 'A124', 'A225', 'C5M', 'C5',
};

const Set<String> _wideTwinTypes = {
  'A359', 'A35K', 'A350',
  'B788', 'B789', 'B78X', 'B787',
  'B772', 'B773', 'B77L', 'B77W', 'B778', 'B779',
  'A332', 'A333', 'A338', 'A339', 'A330',
  'B762', 'B763', 'B764', 'A306', 'A310', 'A30B', 'MD11', 'DC10',
};

const Set<String> _militaryTypes = {
  'C130', 'C30J', 'C17', 'C2', 'A400', 'KC10', 'K35R', 'KC46', 'KC30',
  'F15', 'F16', 'F18', 'F18H', 'F18S', 'F22', 'F35', 'FA18', 'EUFI', 'TYPH',
  'RFAL', 'SU27', 'SU30', 'SU35', 'MG29', 'B52', 'B1', 'B2', 'E3TF', 'E3CF',
  'P8', 'P3', 'V22', 'T38', 'T6', 'HAWK', 'GR4', 'MRTT', 'C295', 'IL78', 'AN12',
};

const Set<String> _heliTypes = {
  'R22', 'R44', 'R66', 'EC35', 'EC45', 'EC55', 'EC75', 'H125', 'H135', 'H145',
  'H160', 'H175', 'H225', 'AS50', 'AS55', 'AS65', 'B06', 'B407', 'B412', 'B429',
  'B505', 'S76', 'S92', 'AW09', 'AW39', 'AW69', 'AW89', 'EH10', 'H60', 'UH60',
  'CH47', 'H47', 'MI8', 'MI17', 'MD52',
};

const Set<String> _smallTypes = {
  'C150', 'C152', 'C172', 'C177', 'C182', 'C206', 'C208', 'C210',
  'PA18', 'PA28', 'PA32', 'PA34', 'PA44', 'PA46',
  'SR20', 'SR22', 'DA20', 'DA40', 'DA42', 'DA62',
  'BE20', 'BE33', 'BE35', 'BE36', 'BE58', 'BE9L',
  'PC12', 'PC24', 'TBM7', 'TBM8', 'TBM9', 'M20P', 'P28A', 'P28R',
  'AT43', 'AT45', 'AT72', 'AT76', 'DH8A', 'DH8B', 'DH8C', 'DH8D', 'DHC6',
  'BN2P', 'SF34', 'SW4', 'C510', 'C525', 'LJ35', 'E50P',
};

const List<String> _militaryCallsigns = [
  'RCH', 'REACH', 'CNV', 'RRR', 'RAF', 'ASCOT', 'GAF', 'IAM', 'BAF', 'CFC',
  'NATO', 'ASY', 'IFC', 'IAF', 'USAF', 'DUKE', 'EVAC', 'NAVY', 'SPAR', 'SAM',
  'KESTREL', 'HAWK', 'COBRA', 'VIPER', 'FURY', 'MAGIC',
];

final RegExp _longHaulCallsign = RegExp(
  r'^(UAE|SIA|QTR|ETD|BAW1|BAW2|AFR0|DLH4|ANA2|JAL4|CPA|KAL|SWR|KLM6|AIC1)',
);

AircraftCategory classifyAircraft({
  String? typeCode,
  String? callsign,
  double? baroAltitude,
  double? velocity,
  bool onGround = false,
}) {
  final type = typeCode?.trim().toUpperCase() ?? '';
  final cs = callsign?.trim().toUpperCase() ?? '';

  if (type.isNotEmpty) {
    if (_a380Types.contains(type)) return AircraftCategory.a380;
    if (_heliTypes.contains(type)) return AircraftCategory.heli;
    if (_militaryTypes.contains(type)) return AircraftCategory.military;
    if (_quadHeavyTypes.contains(type)) return AircraftCategory.quadHeavy;
    if (_wideTwinTypes.contains(type)) return AircraftCategory.wideTwin;
    if (_smallTypes.contains(type)) return AircraftCategory.small;
    if (type.startsWith('A31') ||
        type.startsWith('A32') ||
        type.startsWith('A20') ||
        type.startsWith('A21') ||
        type.startsWith('B73') ||
        type.startsWith('B38') ||
        type.startsWith('B39') ||
        type.startsWith('B75') ||
        type.startsWith('E17') ||
        type.startsWith('E19') ||
        type.startsWith('BCS') ||
        type.startsWith('CRJ')) {
      return AircraftCategory.narrowJet;
    }
  }

  if (cs.isNotEmpty && _militaryCallsigns.any((p) => cs.startsWith(p))) {
    return AircraftCategory.military;
  }

  if (!onGround && velocity != null) {
    if (velocity < 52 && (baroAltitude ?? 9999) < 2000) {
      return AircraftCategory.heli;
    }
    if (velocity < 95 && (baroAltitude ?? 9999) < 4200) {
      return AircraftCategory.small;
    }
  }

  if (cs.isNotEmpty && _longHaulCallsign.hasMatch(cs) && (baroAltitude ?? 0) > 9500) {
    return AircraftCategory.wideTwin;
  }

  return AircraftCategory.narrowJet;
}

final Map<AircraftCategory, Path> _cachedWebAircraftPaths = {
  for (final cat in AircraftCategory.values) cat: _createWebAircraftPath(cat),
};

/// Exact symmetric Flightradar24-style top-down aircraft paths matching the Web PWA
/// (`src/lib/aircraftTypes.ts`), centered at (0, 0) in a 32x32 viewBox facing North (-Y).
Path buildWebAircraftPath(AircraftCategory cat) =>
    _cachedWebAircraftPaths[cat] ?? _cachedWebAircraftPaths[AircraftCategory.narrowJet]!;

Path _polyPath(List<List<double>> pts) {
  final p = Path()..moveTo(pts.first[0], pts.first[1]);
  for (var i = 1; i < pts.length; i++) {
    p.lineTo(pts[i][0], pts[i][1]);
  }
  p.close();
  return p;
}

Path _createWebAircraftPath(AircraftCategory cat) {
  switch (cat) {
    case AircraftCategory.a380:
      return Path()
        ..moveTo(0, -13.6)
        ..cubicTo(1.5, -13.2, 2.4, -10.8, 2.4, -7.5)
        ..lineTo(2.4, -3.2)
        ..lineTo(14.8, 3.2)
        ..lineTo(14.8, 4.9)
        ..lineTo(10.2, 3.8)
        ..lineTo(10.2, 5.2)
        ..lineTo(8.7, 5.2)
        ..lineTo(8.7, 3.4)
        ..lineTo(5.7, 2.6)
        ..lineTo(5.7, 4.0)
        ..lineTo(4.1, 4.0)
        ..lineTo(4.1, 2.2)
        ..lineTo(2.4, 1.8)
        ..lineTo(2.2, 8.4)
        ..lineTo(6.7, 11.4)
        ..lineTo(6.7, 12.6)
        ..lineTo(1.6, 10.9)
        ..lineTo(0.6, 13.0)
        ..lineTo(0, 13.5)
        ..lineTo(-0.6, 13.0)
        ..lineTo(-1.6, 10.9)
        ..lineTo(-6.7, 12.6)
        ..lineTo(-6.7, 11.4)
        ..lineTo(-2.2, 8.4)
        ..lineTo(-2.4, 1.8)
        ..lineTo(-4.1, 2.2)
        ..lineTo(-4.1, 4.0)
        ..lineTo(-5.7, 4.0)
        ..lineTo(-5.7, 2.6)
        ..lineTo(-8.7, 3.4)
        ..lineTo(-8.7, 5.2)
        ..lineTo(-10.2, 5.2)
        ..lineTo(-10.2, 3.8)
        ..lineTo(-14.8, 4.9)
        ..lineTo(-14.8, 3.2)
        ..lineTo(-2.4, -3.2)
        ..lineTo(-2.4, -7.5)
        ..cubicTo(-2.4, -10.8, -1.5, -13.2, 0, -13.6)
        ..close();

    case AircraftCategory.quadHeavy:
      return Path()
        ..moveTo(0, -13.8)
        ..cubicTo(1.2, -13.0, 1.9, -10.2, 1.9, -7.2)
        ..lineTo(1.9, -3.0)
        ..lineTo(13.8, 4.1)
        ..lineTo(13.8, 5.4)
        ..lineTo(9.2, 4.0)
        ..lineTo(9.2, 5.3)
        ..lineTo(8.0, 5.3)
        ..lineTo(8.0, 3.6)
        ..lineTo(5.2, 2.7)
        ..lineTo(5.2, 4.0)
        ..lineTo(3.9, 4.0)
        ..lineTo(3.9, 2.3)
        ..lineTo(1.9, 1.7)
        ..lineTo(1.7, 9.0)
        ..lineTo(6.0, 11.7)
        ..lineTo(6.0, 12.8)
        ..lineTo(1.3, 11.0)
        ..lineTo(0.5, 13.2)
        ..lineTo(0, 13.7)
        ..lineTo(-0.5, 13.2)
        ..lineTo(-1.3, 11.0)
        ..lineTo(-6.0, 12.8)
        ..lineTo(-6.0, 11.7)
        ..lineTo(-1.7, 9.0)
        ..lineTo(-1.9, 1.7)
        ..lineTo(-3.9, 2.3)
        ..lineTo(-3.9, 4.0)
        ..lineTo(-5.2, 4.0)
        ..lineTo(-5.2, 2.7)
        ..lineTo(-8.0, 3.6)
        ..lineTo(-8.0, 5.3)
        ..lineTo(-9.2, 5.3)
        ..lineTo(-9.2, 4.0)
        ..lineTo(-13.8, 5.4)
        ..lineTo(-13.8, 4.1)
        ..lineTo(-1.9, -3.0)
        ..lineTo(-1.9, -7.2)
        ..cubicTo(-1.9, -10.2, -1.2, -13.0, 0, -13.8)
        ..close();

    case AircraftCategory.wideTwin:
      return Path()
        ..moveTo(0, -13.2)
        ..cubicTo(1.1, -12.4, 1.8, -9.8, 1.8, -6.8)
        ..lineTo(1.8, -2.4)
        ..lineTo(12.8, 3.2)
        ..lineTo(12.8, 4.5)
        ..lineTo(5.6, 2.3)
        ..lineTo(5.6, 3.5)
        ..lineTo(4.1, 3.5)
        ..lineTo(4.1, 1.9)
        ..lineTo(1.8, 1.2)
        ..lineTo(1.6, 8.6)
        ..lineTo(5.4, 11.0)
        ..lineTo(5.4, 12.1)
        ..lineTo(1.1, 10.6)
        ..lineTo(0.4, 12.7)
        ..lineTo(0, 13.2)
        ..lineTo(-0.4, 12.7)
        ..lineTo(-1.1, 10.6)
        ..lineTo(-5.4, 12.1)
        ..lineTo(-5.4, 11.0)
        ..lineTo(-1.6, 8.6)
        ..lineTo(-1.8, 1.2)
        ..lineTo(-4.1, 1.9)
        ..lineTo(-4.1, 3.5)
        ..lineTo(-5.6, 3.5)
        ..lineTo(-5.6, 2.3)
        ..lineTo(-12.8, 4.5)
        ..lineTo(-12.8, 3.2)
        ..lineTo(-1.8, -2.4)
        ..lineTo(-1.8, -6.8)
        ..cubicTo(-1.8, -9.8, -1.1, -12.4, 0, -13.2)
        ..close();

    case AircraftCategory.narrowJet:
      return Path()
        ..moveTo(0, -12.2)
        ..cubicTo(0.9, -11.4, 1.5, -9.0, 1.5, -6.2)
        ..lineTo(1.5, -1.9)
        ..lineTo(10.6, 2.7)
        ..lineTo(10.6, 3.9)
        ..lineTo(4.5, 2.0)
        ..lineTo(4.5, 3.0)
        ..lineTo(3.4, 3.0)
        ..lineTo(3.4, 1.6)
        ..lineTo(1.5, 1.1)
        ..lineTo(1.3, 7.8)
        ..lineTo(4.4, 9.8)
        ..lineTo(4.4, 10.8)
        ..lineTo(0.9, 9.5)
        ..lineTo(0.35, 11.4)
        ..lineTo(0, 11.9)
        ..lineTo(-0.35, 11.4)
        ..lineTo(-0.9, 9.5)
        ..lineTo(-4.4, 10.8)
        ..lineTo(-4.4, 9.8)
        ..lineTo(-1.3, 7.8)
        ..lineTo(-1.5, 1.1)
        ..lineTo(-3.4, 1.6)
        ..lineTo(-3.4, 3.0)
        ..lineTo(-4.5, 3.0)
        ..lineTo(-4.5, 2.0)
        ..lineTo(-10.6, 3.9)
        ..lineTo(-10.6, 2.7)
        ..lineTo(-1.5, -1.9)
        ..lineTo(-1.5, -6.2)
        ..cubicTo(-1.5, -9.0, -0.9, -11.4, 0, -12.2)
        ..close();

    case AircraftCategory.military:
      return _polyPath(const [
        [0, -13.2], [1.2, -8.2], [2.1, -2.8], [3.2, -1.2], [10.4, 5.0],
        [10.4, 6.6], [3.1, 6.2], [2.5, 10.4], [5.2, 11.9], [5.2, 12.8],
        [1.3, 11.6], [0.7, 13.0], [0, 11.9], [-0.7, 13.0], [-1.3, 11.6],
        [-5.2, 12.8], [-5.2, 11.9], [-2.5, 10.4], [-3.1, 6.2], [-10.4, 6.6],
        [-10.4, 5.0], [-3.2, -1.2], [-2.1, -2.8], [-1.2, -8.2],
      ]);

    case AircraftCategory.small:
      return _polyPath(const [
        [-2.2, -11.8], [2.2, -11.8], [2.2, -11.0], [0.6, -11.0], [1.2, -8.5],
        [1.3, -3.2], [10.4, -2.2], [10.4, 0.3], [1.3, 0.2], [1.0, 7.6],
        [4.1, 9.0], [4.1, 10.0], [0.7, 9.4], [0, 10.8], [-0.7, 9.4],
        [-4.1, 10.0], [-4.1, 9.0], [-1.0, 7.6], [-1.3, 0.2], [-10.4, 0.3],
        [-10.4, -2.2], [-1.3, -3.2], [-1.2, -8.5], [-0.6, -11.0], [-2.2, -11.0],
      ]);

    case AircraftCategory.heli:
      return Path()
        ..moveTo(0, -7.2)
        ..cubicTo(1.8, -7.2, 2.8, -4.8, 2.6, -1.5)
        ..cubicTo(2.5, 0.6, 1.8, 1.9, 1.0, 2.5)
        ..lineTo(0.7, 9.6)
        ..lineTo(2.9, 10.6)
        ..lineTo(2.9, 11.6)
        ..lineTo(-2.9, 11.6)
        ..lineTo(-2.9, 10.6)
        ..lineTo(-0.7, 9.6)
        ..lineTo(-1.0, 2.5)
        ..cubicTo(-1.8, 1.9, -2.5, 0.6, -2.6, -1.5)
        ..cubicTo(-2.8, -4.8, -1.8, -7.2, 0, -7.2)
        ..close()
        ..addRect(const Rect.fromLTRB(-9.5, -2.1, 9.5, -0.8))
        ..addRect(const Rect.fromLTRB(-0.65, -10.8, 0.65, 7.2));
  }
}

class AircraftSilhouette extends StatelessWidget {
  final AircraftCategory category;
  final Color color;
  final double size;

  const AircraftSilhouette({
    super.key,
    required this.category,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _AircraftSilhouettePainter(category: category, color: color),
    );
  }
}

class _AircraftSilhouettePainter extends CustomPainter {
  final AircraftCategory category;
  final Color color;

  _AircraftSilhouettePainter({required this.category, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 32.0;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(s, s);

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final path = buildWebAircraftPath(category);
    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AircraftSilhouettePainter oldDelegate) =>
      oldDelegate.category != category || oldDelegate.color != color;
}
