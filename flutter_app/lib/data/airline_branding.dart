import 'package:flutter/material.dart';

class AirlineBrand {
  final String icao;
  final String iata;
  final String name;
  final int bgHex;
  final int fgHex;
  final String? logoUrl;

  const AirlineBrand({
    required this.icao,
    required this.iata,
    required this.name,
    required this.bgHex,
    required this.fgHex,
    this.logoUrl,
  });

  String get shortCode => iata.isNotEmpty ? iata : (icao.length > 3 ? icao.substring(0, 3) : icao);
}

const Map<String, AirlineBrand> kAirlineBrandsByIcao = {
  'AIC': AirlineBrand(icao: 'AIC', iata: 'AI', name: 'Air India', bgHex: 0xFF9E1B32, fgHex: 0xFFFFFFFF, logoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/b/bf/Air_India_2023.svg/120px-Air_India_2023.svg.png'),
  'IGO': AirlineBrand(icao: 'IGO', iata: '6E', name: 'IndiGo', bgHex: 0xFF001B94, fgHex: 0xFFFFFFFF, logoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/69/IndiGo_Airlines_logo.svg/120px-IndiGo_Airlines_logo.svg.png'),
  'AKJ': AirlineBrand(icao: 'AKJ', iata: 'QP', name: 'Akasa Air', bgHex: 0xFFFF6600, fgHex: 0xFFFFFFFF),
  'AXB': AirlineBrand(icao: 'AXB', iata: 'IX', name: 'Air India Express', bgHex: 0xFFC2410C, fgHex: 0xFFFFFFFF),
  'SEJ': AirlineBrand(icao: 'SEJ', iata: 'SG', name: 'SpiceJet', bgHex: 0xFFDC2626, fgHex: 0xFFFFFFFF),
  'VTI': AirlineBrand(icao: 'VTI', iata: 'UK', name: 'Vistara', bgHex: 0xFF581C87, fgHex: 0xFFFDE68A),
  'UAE': AirlineBrand(icao: 'UAE', iata: 'EK', name: 'Emirates', bgHex: 0xFFD71920, fgHex: 0xFFFFFFFF, logoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d0/Emirates_logo.svg/120px-Emirates_logo.svg.png'),
  'ETD': AirlineBrand(icao: 'ETD', iata: 'EY', name: 'Etihad Airways', bgHex: 0xFF8C6239, fgHex: 0xFFFDE68A),
  'QTR': AirlineBrand(icao: 'QTR', iata: 'QR', name: 'Qatar Airways', bgHex: 0xFF5C0632, fgHex: 0xFFFFFFFF, logoUrl: 'https://upload.wikimedia.org/wikipedia/en/thumb/9/9b/Qatar_Airways_Logo.svg/120px-Qatar_Airways_Logo.svg.png'),
  'FDB': AirlineBrand(icao: 'FDB', iata: 'FZ', name: 'flydubai', bgHex: 0xFF0077C8, fgHex: 0xFFFFFFFF),
  'SIA': AirlineBrand(icao: 'SIA', iata: 'SQ', name: 'Singapore Airlines', bgHex: 0xFF0B2265, fgHex: 0xFFFBBF24),
  'CPA': AirlineBrand(icao: 'CPA', iata: 'CX', name: 'Cathay Pacific', bgHex: 0xFF006564, fgHex: 0xFFFFFFFF),
  'DLH': AirlineBrand(icao: 'DLH', iata: 'LH', name: 'Lufthansa', bgHex: 0xFF05164D, fgHex: 0xFFFBBF24, logoUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b8/Lufthansa_Logo_2018.svg/120px-Lufthansa_Logo_2018.svg.png'),
  'BAW': AirlineBrand(icao: 'BAW', iata: 'BA', name: 'British Airways', bgHex: 0xFF075AAA, fgHex: 0xFFFFFFFF),
  'AFR': AirlineBrand(icao: 'AFR', iata: 'AF', name: 'Air France', bgHex: 0xFF002157, fgHex: 0xFFFFFFFF),
  'KLM': AirlineBrand(icao: 'KLM', iata: 'KL', name: 'KLM', bgHex: 0xFF00A1DE, fgHex: 0xFFFFFFFF),
  'THY': AirlineBrand(icao: 'THY', iata: 'TK', name: 'Turkish Airlines', bgHex: 0xFFC8102E, fgHex: 0xFFFFFFFF),
  'ANA': AirlineBrand(icao: 'ANA', iata: 'NH', name: 'ANA', bgHex: 0xFF00467F, fgHex: 0xFFFFFFFF),
  'JAL': AirlineBrand(icao: 'JAL', iata: 'JL', name: 'Japan Airlines', bgHex: 0xFFCC0000, fgHex: 0xFFFFFFFF),
  'QFA': AirlineBrand(icao: 'QFA', iata: 'QF', name: 'Qantas', bgHex: 0xFFE40000, fgHex: 0xFFFFFFFF),
  'DAL': AirlineBrand(icao: 'DAL', iata: 'DL', name: 'Delta Air Lines', bgHex: 0xFF003366, fgHex: 0xFFFFFFFF),
  'UAL': AirlineBrand(icao: 'UAL', iata: 'UA', name: 'United Airlines', bgHex: 0xFF005DAA, fgHex: 0xFFFFFFFF),
  'AAL': AirlineBrand(icao: 'AAL', iata: 'AA', name: 'American Airlines', bgHex: 0xFF0078D2, fgHex: 0xFFFFFFFF),
  'SWA': AirlineBrand(icao: 'SWA', iata: 'WN', name: 'Southwest', bgHex: 0xFF304CB2, fgHex: 0xFFFBBF24),
  'RYR': AirlineBrand(icao: 'RYR', iata: 'FR', name: 'Ryanair', bgHex: 0xFF073590, fgHex: 0xFFF1C933),
  'EZY': AirlineBrand(icao: 'EZY', iata: 'U2', name: 'easyJet', bgHex: 0xFFFF6600, fgHex: 0xFFFFFFFF),
  'VIR': AirlineBrand(icao: 'VIR', iata: 'VS', name: 'Virgin Atlantic', bgHex: 0xFFAA1F2E, fgHex: 0xFFFFFFFF),
  'SWR': AirlineBrand(icao: 'SWR', iata: 'LX', name: 'SWISS', bgHex: 0xFFD9000D, fgHex: 0xFFFFFFFF),
  'AUA': AirlineBrand(icao: 'AUA', iata: 'OS', name: 'Austrian', bgHex: 0xFFE30613, fgHex: 0xFFFFFFFF),
  'KAL': AirlineBrand(icao: 'KAL', iata: 'KE', name: 'Korean Air', bgHex: 0xFF0073CE, fgHex: 0xFFFFFFFF),
  'THA': AirlineBrand(icao: 'THA', iata: 'TG', name: 'Thai Airways', bgHex: 0xFF4F2683, fgHex: 0xFFFBBF24),
  'MAS': AirlineBrand(icao: 'MAS', iata: 'MH', name: 'Malaysia Airlines', bgHex: 0xFF002D72, fgHex: 0xFFFFFFFF),
  'ALK': AirlineBrand(icao: 'ALK', iata: 'UL', name: 'SriLankan', bgHex: 0xFF0F2C59, fgHex: 0xFFF59E0B),
  'FDX': AirlineBrand(icao: 'FDX', iata: 'FX', name: 'FedEx', bgHex: 0xFF4D148C, fgHex: 0xFFFF6600),
  'UPS': AirlineBrand(icao: 'UPS', iata: '5X', name: 'UPS Airlines', bgHex: 0xFF351C15, fgHex: 0xFFFFB500),
  'CLX': AirlineBrand(icao: 'CLX', iata: 'CV', name: 'Cargolux', bgHex: 0xFFB91C1C, fgHex: 0xFFFFFFFF),
  'SVA': AirlineBrand(icao: 'SVA', iata: 'SV', name: 'Saudia', bgHex: 0xFF006747, fgHex: 0xFFFBBF24),
  'MSR': AirlineBrand(icao: 'MSR', iata: 'MS', name: 'EgyptAir', bgHex: 0xFF002A5C, fgHex: 0xFFFBBF24),
  'ETH': AirlineBrand(icao: 'ETH', iata: 'ET', name: 'Ethiopian', bgHex: 0xFF007A3D, fgHex: 0xFFFCD116),
  'ACA': AirlineBrand(icao: 'ACA', iata: 'AC', name: 'Air Canada', bgHex: 0xFFD80621, fgHex: 0xFFFFFFFF),
  'LAN': AirlineBrand(icao: 'LAN', iata: 'LA', name: 'LATAM', bgHex: 0xFF1B0088, fgHex: 0xFFED1650),
  'CSN': AirlineBrand(icao: 'CSN', iata: 'CZ', name: 'China Southern', bgHex: 0xFF008ED6, fgHex: 0xFFFFFFFF),
  'CES': AirlineBrand(icao: 'CES', iata: 'MU', name: 'China Eastern', bgHex: 0xFF0A2463, fgHex: 0xFFEF4444),
  'CCA': AirlineBrand(icao: 'CCA', iata: 'CA', name: 'Air China', bgHex: 0xFFC8102E, fgHex: 0xFFFFFFFF),
};

/// Resolves brand identity from transponder callsign prefix, operator ICAO, or airline name.
AirlineBrand resolveAirlineBrand({
  String? callsign,
  String? operatorIcao,
  String? airlineName,
}) {
  final op = operatorIcao?.trim().toUpperCase();
  if (op != null && kAirlineBrandsByIcao.containsKey(op)) {
    return kAirlineBrandsByIcao[op]!;
  }
  final cs = callsign?.trim().toUpperCase() ?? '';
  if (cs.length >= 3) {
    final prefix = cs.substring(0, 3);
    if (kAirlineBrandsByIcao.containsKey(prefix)) {
      return kAirlineBrandsByIcao[prefix]!;
    }
    if (RegExp(r'^[A-Z]{3}$').hasMatch(prefix)) {
      return AirlineBrand(
        icao: prefix,
        iata: prefix.substring(0, 2),
        name: airlineName?.trim().isNotEmpty == true ? airlineName!.trim() : prefix,
        bgHex: 0xFF334155,
        fgHex: 0xFFFFFFFF,
      );
    }
  }
  final cleanName = airlineName?.trim() ?? '';
  final fallback = cleanName.length >= 2 ? cleanName.substring(0, 2).toUpperCase() : 'FL';
  return AirlineBrand(
    icao: fallback,
    iata: fallback,
    name: cleanName.isNotEmpty ? cleanName : 'Unknown Operator',
    bgHex: 0xFF475569,
    fgHex: 0xFFFFFFFF,
  );
}

/// Compact airline icon badge.
/// Keep [allowNetworkLogo] `false` on map markers for smooth 60/120 FPS rendering,
/// and `true` strictly inside the selected-aircraft panel.
class AirlineBadge extends StatelessWidget {
  final AirlineBrand brand;
  final double size;
  final bool allowNetworkLogo;

  const AirlineBadge({
    super.key,
    required this.brand,
    this.size = 20,
    this.allowNetworkLogo = false,
  });

  @override
  Widget build(BuildContext context) {
    final monogram = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color(brand.bgHex),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      alignment: Alignment.center,
      child: Text(
        brand.shortCode.length > 2 ? brand.shortCode.substring(0, 2) : brand.shortCode,
        style: TextStyle(
          color: Color(brand.fgHex),
          fontSize: (size * 0.44).clamp(7.0, 14.0),
          fontWeight: FontWeight.w900,
          letterSpacing: -0.3,
        ),
      ),
    );

    if (!allowNetworkLogo || brand.logoUrl == null) return monogram;

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.black12),
      ),
      child: Image.network(
        brand.logoUrl!,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => monogram,
      ),
    );
  }
}
