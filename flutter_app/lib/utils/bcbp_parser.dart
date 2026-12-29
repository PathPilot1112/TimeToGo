class ParsedBcbp {
  final String passengerLastName;
  final String pnr;
  final String originIata;
  final String destIata;
  final String carrierCode;
  final String flightNumber;
  final String callsign;
  final String cabin;
  final String seat;

  const ParsedBcbp({
    required this.passengerLastName,
    required this.pnr,
    required this.originIata,
    required this.destIata,
    required this.carrierCode,
    required this.flightNumber,
    required this.callsign,
    required this.cabin,
    required this.seat,
  });
}

/// Parses an IATA Resolution 792 Bar Coded Boarding Pass (PDF417 / Aztec / QR).
ParsedBcbp? parseBcbp(String raw) {
  final text = raw.trim();
  if (!text.startsWith('M') || text.length < 58) return null;

  try {
    final nameField = text.substring(2, 22).trim();
    final lastName = nameField.contains('/')
        ? nameField.split('/').first.trim().toUpperCase()
        : nameField.split(RegExp(r'\s+')).first.toUpperCase();

    final pnr = text.substring(23, 30).trim().toUpperCase();
    final origin = text.substring(30, 33).trim().toUpperCase();
    final dest = text.substring(33, 36).trim().toUpperCase();
    final carrier = text.substring(36, 39).trim().toUpperCase();
    final flightNumRaw = text.substring(39, 44).trim().replaceFirst(RegExp(r'^0+'), '');
    final compartment = text.substring(47, 48).trim().toUpperCase();
    final seatRaw = text.substring(48, 52).trim().replaceFirst(RegExp(r'^0+'), '').toUpperCase();

    if (!RegExp(r'^[A-Z]{3}$').hasMatch(origin) || !RegExp(r'^[A-Z]{3}$').hasMatch(dest)) {
      return null;
    }

    String cabin;
    switch (compartment) {
      case 'F':
        cabin = 'First Class';
        break;
      case 'J':
      case 'C':
      case 'D':
        cabin = 'Business';
        break;
      case 'W':
        cabin = 'Premium Economy';
        break;
      default:
        cabin = 'Main Cabin';
    }

    final flightNumber = flightNumRaw.isEmpty ? carrier : '$carrier$flightNumRaw';
    return ParsedBcbp(
      passengerLastName: lastName.isEmpty ? 'TRAVELER' : lastName,
      pnr: pnr.isEmpty ? 'BCBP01' : pnr,
      originIata: origin,
      destIata: dest,
      carrierCode: carrier,
      flightNumber: flightNumber,
      callsign: flightNumber.replaceAll(' ', ''),
      cabin: cabin,
      seat: seatRaw.isEmpty ? '—' : seatRaw,
    );
  } catch (_) {
    return null;
  }
}
