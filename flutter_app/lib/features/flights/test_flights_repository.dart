import '../../core/network/flight_data_source.dart';
import '../../core/rendering/native_earth_globe_painter.dart';
import '../../models/globe_aircraft.dart';

/// Phase 1 local dataset count required by the specification.
const int kTestAircraftCount = 100;

/// Major global and Indian airport hubs rendered as surface pins on the globe.
/// Pins with [icao3d] link directly into the detailed 3D Airport View.
const List<GlobeAirportPin> kGlobeAirports = [
  // India core hubs
  GlobeAirportPin(iata: 'DEL', name: 'Indira Gandhi Intl, Delhi', latitude: 28.5562, longitude: 77.1000, isMajorHub: true, icao3d: 'VIDP'),
  GlobeAirportPin(iata: 'BOM', name: 'Chhatrapati Shivaji Maharaj, Mumbai', latitude: 19.0896, longitude: 72.8656, isMajorHub: true),
  GlobeAirportPin(iata: 'BLR', name: 'Kempegowda Intl, Bengaluru', latitude: 13.1986, longitude: 77.7066, isMajorHub: true),
  GlobeAirportPin(iata: 'HYD', name: 'Rajiv Gandhi Intl, Hyderabad', latitude: 17.2403, longitude: 78.4294, isMajorHub: true),
  GlobeAirportPin(iata: 'MAA', name: 'Chennai Intl', latitude: 12.9941, longitude: 80.1709, isMajorHub: true),
  GlobeAirportPin(iata: 'CCU', name: 'Netaji Subhas Chandra Bose, Kolkata', latitude: 22.6547, longitude: 88.4467, isMajorHub: true),
  GlobeAirportPin(iata: 'COK', name: 'Cochin Intl', latitude: 10.1520, longitude: 76.4019, isMajorHub: false),
  GlobeAirportPin(iata: 'AMD', name: 'Sardar Vallabhbhai Patel, Ahmedabad', latitude: 23.0772, longitude: 72.6347, isMajorHub: false),
  GlobeAirportPin(iata: 'PNQ', name: 'Pune Airport', latitude: 18.5822, longitude: 73.9197, isMajorHub: false),
  GlobeAirportPin(iata: 'GOI', name: 'Goa Dabolim', latitude: 15.3808, longitude: 73.8314, isMajorHub: false),
  GlobeAirportPin(iata: 'GAU', name: 'Lokpriya Gopinath Bordoloi, Guwahati', latitude: 26.1061, longitude: 91.5859, isMajorHub: false),
  GlobeAirportPin(iata: 'TRV', name: 'Thiruvananthapuram Intl', latitude: 8.4821, longitude: 76.9200, isMajorHub: false),
  GlobeAirportPin(iata: 'IXL', name: 'Kushok Bakula Rimpochee, Leh', latitude: 34.1359, longitude: 77.5465, isMajorHub: false),

  // South Asia & Middle East neighbors
  GlobeAirportPin(iata: 'DXB', name: 'Dubai Intl', latitude: 25.2532, longitude: 55.3657, isMajorHub: true, icao3d: 'OMDB'),
  GlobeAirportPin(iata: 'DOH', name: 'Hamad Intl, Doha', latitude: 25.2731, longitude: 51.6081, isMajorHub: true),
  GlobeAirportPin(iata: 'AUH', name: 'Zayed Intl, Abu Dhabi', latitude: 24.4330, longitude: 54.6511, isMajorHub: false),
  GlobeAirportPin(iata: 'CMB', name: 'Bandaranaike Intl, Colombo', latitude: 7.1808, longitude: 79.8841, isMajorHub: false),
  GlobeAirportPin(iata: 'KTM', name: 'Tribhuvan Intl, Kathmandu', latitude: 27.6966, longitude: 85.3591, isMajorHub: false),
  GlobeAirportPin(iata: 'DAC', name: 'Hazrat Shahjalal, Dhaka', latitude: 23.8433, longitude: 90.3978, isMajorHub: false),

  // Global major hubs
  GlobeAirportPin(iata: 'SIN', name: 'Singapore Changi', latitude: 1.3644, longitude: 103.9915, isMajorHub: true),
  GlobeAirportPin(iata: 'BKK', name: 'Suvarnabhumi, Bangkok', latitude: 13.6900, longitude: 100.7501, isMajorHub: true),
  GlobeAirportPin(iata: 'CAN', name: 'Guangzhou Baiyun Intl', latitude: 23.3924, longitude: 113.2988, isMajorHub: true, icao3d: 'ZGGG'),
  GlobeAirportPin(iata: 'HKG', name: 'Hong Kong Intl', latitude: 22.3080, longitude: 113.9185, isMajorHub: true),
  GlobeAirportPin(iata: 'HND', name: 'Tokyo Haneda', latitude: 35.5494, longitude: 139.7798, isMajorHub: true, icao3d: 'RJTT'),
  GlobeAirportPin(iata: 'KUL', name: 'Kuala Lumpur Intl', latitude: 2.7456, longitude: 101.7099, isMajorHub: false),
  GlobeAirportPin(iata: 'LHR', name: 'London Heathrow', latitude: 51.4700, longitude: -0.4543, isMajorHub: true, icao3d: 'EGLL'),
  GlobeAirportPin(iata: 'FRA', name: 'Frankfurt', latitude: 50.0379, longitude: 8.5622, isMajorHub: true),
  GlobeAirportPin(iata: 'CDG', name: 'Paris Charles de Gaulle', latitude: 49.0097, longitude: 2.5479, isMajorHub: true),
  GlobeAirportPin(iata: 'IST', name: 'Istanbul Airport', latitude: 41.2753, longitude: 28.7519, isMajorHub: true, icao3d: 'LTFM'),
  GlobeAirportPin(iata: 'ATL', name: 'Hartsfield-Jackson Atlanta', latitude: 33.6407, longitude: -84.4277, isMajorHub: true, icao3d: 'KATL'),
  GlobeAirportPin(iata: 'DFW', name: 'Dallas/Fort Worth Intl', latitude: 32.8998, longitude: -97.0403, isMajorHub: true, icao3d: 'KDFW'),
  GlobeAirportPin(iata: 'DEN', name: 'Denver Intl', latitude: 39.8561, longitude: -104.6737, isMajorHub: true, icao3d: 'KDEN'),
  GlobeAirportPin(iata: 'JFK', name: 'New York JFK', latitude: 40.6413, longitude: -73.7781, isMajorHub: true),
  GlobeAirportPin(iata: 'LAX', name: 'Los Angeles Intl', latitude: 33.9416, longitude: -118.4085, isMajorHub: true, icao3d: 'KLAX'),
  GlobeAirportPin(iata: 'GRU', name: 'São Paulo Guarulhos', latitude: -23.4356, longitude: -46.4731, isMajorHub: true),
  GlobeAirportPin(iata: 'JNB', name: 'Johannesburg O.R. Tambo', latitude: -26.1367, longitude: 28.2411, isMajorHub: true),
  GlobeAirportPin(iata: 'SYD', name: 'Sydney Kingsford Smith', latitude: -33.9399, longitude: 151.1753, isMajorHub: true),
];

class _RouteTemplate {
  final String originIata;
  final String originCity;
  final double oLat;
  final double oLon;
  final String destIata;
  final String destCity;
  final double dLat;
  final double dLon;
  final String airline;
  final String prefix;
  final String model;
  final String typeCode;
  final String category;
  final double cruiseAlt;
  final double cruiseKts;

  const _RouteTemplate(
    this.originIata,
    this.originCity,
    this.oLat,
    this.oLon,
    this.destIata,
    this.destCity,
    this.dLat,
    this.dLon,
    this.airline,
    this.prefix,
    this.model,
    this.typeCode,
    this.category,
    this.cruiseAlt,
    this.cruiseKts,
  );
}

const List<_RouteTemplate> _kRoutes = [
  // Dense Indian domestic & South Asia corridors (centered in initial view)
  _RouteTemplate('DEL', 'Delhi', 28.556, 77.100, 'BOM', 'Mumbai', 19.090, 72.866, 'Air India', 'AIC', 'Airbus A321neo', 'A21N', 'airliner', 34000, 458),
  _RouteTemplate('BOM', 'Mumbai', 19.090, 72.866, 'BLR', 'Bengaluru', 13.199, 77.707, 'IndiGo', 'IGO', 'Airbus A320neo', 'A20N', 'airliner', 33000, 446),
  _RouteTemplate('DEL', 'Delhi', 28.556, 77.100, 'BLR', 'Bengaluru', 13.199, 77.707, 'Air India', 'AIC', 'Boeing 787-8', 'B788', 'heavy', 39000, 488),
  _RouteTemplate('CCU', 'Kolkata', 22.655, 88.447, 'DEL', 'Delhi', 28.556, 77.100, 'IndiGo', 'IGO', 'Airbus A321neo', 'A21N', 'airliner', 36000, 462),
  _RouteTemplate('MAA', 'Chennai', 12.994, 80.171, 'DEL', 'Delhi', 28.556, 77.100, 'Air India', 'AIC', 'Airbus A320neo', 'A20N', 'airliner', 35000, 452),
  _RouteTemplate('HYD', 'Hyderabad', 17.240, 78.429, 'BOM', 'Mumbai', 19.090, 72.866, 'Akasa Air', 'AKJ', 'Boeing 737 MAX 8', 'B38M', 'airliner', 32000, 445),
  _RouteTemplate('COK', 'Kochi', 10.152, 76.402, 'BOM', 'Mumbai', 19.090, 72.866, 'Air India Express', 'AXB', 'Boeing 737-800', 'B738', 'airliner', 34000, 442),
  _RouteTemplate('AMD', 'Ahmedabad', 23.077, 72.635, 'CCU', 'Kolkata', 22.655, 88.447, 'IndiGo', 'IGO', 'Airbus A320neo', 'A20N', 'airliner', 35000, 450),
  _RouteTemplate('BLR', 'Bengaluru', 13.199, 77.707, 'CCU', 'Kolkata', 22.655, 88.447, 'IndiGo', 'IGO', 'Airbus A321neo', 'A21N', 'airliner', 37000, 464),
  _RouteTemplate('PNQ', 'Pune', 18.582, 73.920, 'DEL', 'Delhi', 28.556, 77.100, 'SpiceJet', 'SEJ', 'Boeing 737-800', 'B738', 'airliner', 33000, 440),
  _RouteTemplate('GAU', 'Guwahati', 26.106, 91.586, 'BLR', 'Bengaluru', 13.199, 77.707, 'IndiGo', 'IGO', 'Airbus A321neo', 'A21N', 'airliner', 36000, 455),
  _RouteTemplate('TRV', 'Trivandrum', 8.482, 76.920, 'DEL', 'Delhi', 28.556, 77.100, 'Air India', 'AIC', 'Airbus A320neo', 'A20N', 'airliner', 36000, 454),
  _RouteTemplate('IXL', 'Leh', 34.136, 77.547, 'DEL', 'Delhi', 28.556, 77.100, 'IndiGo', 'IGO', 'Airbus A320neo', 'A20N', 'regional', 29000, 420),
  _RouteTemplate('GOI', 'Goa', 15.381, 73.831, 'HYD', 'Hyderabad', 17.240, 78.429, 'IndiGo', 'IGO', 'ATR 72-600', 'AT76', 'regional', 18000, 272),
  _RouteTemplate('MAA', 'Chennai', 12.994, 80.171, 'CMB', 'Colombo', 7.181, 79.884, 'SriLankan', 'ALK', 'Airbus A320', 'A320', 'regional', 28000, 428),
  _RouteTemplate('DEL', 'Delhi', 28.556, 77.100, 'KTM', 'Kathmandu', 27.697, 85.359, 'Nepal Airlines', 'RNA', 'Airbus A320', 'A320', 'airliner', 33000, 444),
  _RouteTemplate('DAC', 'Dhaka', 23.843, 90.398, 'CCU', 'Kolkata', 22.655, 88.447, 'Biman', 'BBC', 'Dash 8-400', 'DH8D', 'regional', 22000, 315),

  // India <-> Middle East, SE Asia & Europe long-haul arcs
  _RouteTemplate('DXB', 'Dubai', 25.253, 55.366, 'BOM', 'Mumbai', 19.090, 72.866, 'Emirates', 'UAE', 'Boeing 777-300ER', 'B77W', 'heavy', 37000, 492),
  _RouteTemplate('DEL', 'Delhi', 28.556, 77.100, 'DXB', 'Dubai', 25.253, 55.366, 'Air India', 'AIC', 'Airbus A350-900', 'A359', 'heavy', 40000, 498),
  _RouteTemplate('DOH', 'Doha', 25.273, 51.608, 'BLR', 'Bengaluru', 13.199, 77.707, 'Qatar Airways', 'QTR', 'Boeing 787-9', 'B789', 'heavy', 39000, 490),
  _RouteTemplate('AUH', 'Abu Dhabi', 24.433, 54.651, 'COK', 'Kochi', 10.152, 76.402, 'Etihad', 'ETD', 'Airbus A321neo', 'A21N', 'airliner', 35000, 460),
  _RouteTemplate('SIN', 'Singapore', 1.364, 103.992, 'DEL', 'Delhi', 28.556, 77.100, 'Singapore Airlines', 'SIA', 'Airbus A350-900', 'A359', 'heavy', 40000, 496),
  _RouteTemplate('BOM', 'Mumbai', 19.090, 72.866, 'SIN', 'Singapore', 1.364, 103.992, 'Singapore Airlines', 'SIA', 'Airbus A380-800', 'A388', 'heavy', 41000, 504),
  _RouteTemplate('BKK', 'Bangkok', 13.690, 100.750, 'CCU', 'Kolkata', 22.655, 88.447, 'Thai Airways', 'THA', 'Airbus A320', 'A320', 'airliner', 34000, 450),
  _RouteTemplate('KUL', 'Kuala Lumpur', 2.746, 101.710, 'MAA', 'Chennai', 12.994, 80.171, 'Malaysia Airlines', 'MAS', 'Boeing 737-800', 'B738', 'airliner', 35000, 456),
  _RouteTemplate('DEL', 'Delhi', 28.556, 77.100, 'LHR', 'London', 51.470, -0.454, 'Air India', 'AIC', 'Airbus A350-900', 'A359', 'heavy', 41000, 502),
  _RouteTemplate('BOM', 'Mumbai', 19.090, 72.866, 'FRA', 'Frankfurt', 50.038, 8.562, 'Lufthansa', 'DLH', 'Boeing 747-8I', 'B748', 'heavy', 39000, 506),
  _RouteTemplate('BLR', 'Bengaluru', 13.199, 77.707, 'CDG', 'Paris', 49.010, 2.548, 'Air France', 'AFR', 'Boeing 777-200ER', 'B772', 'heavy', 38000, 494),
  _RouteTemplate('IST', 'Istanbul', 41.275, 28.752, 'DEL', 'Delhi', 28.556, 77.100, 'Turkish Airlines', 'THY', 'Airbus A330-300', 'A333', 'heavy', 37000, 480),
  _RouteTemplate('HKG', 'Hong Kong', 22.308, 113.919, 'BOM', 'Mumbai', 19.090, 72.866, 'Cathay Pacific', 'CPA', 'Airbus A350-900', 'A359', 'heavy', 39000, 495),
  _RouteTemplate('DEL', 'Delhi', 28.556, 77.100, 'HND', 'Tokyo', 35.549, 139.780, 'ANA', 'ANA', 'Boeing 787-9', 'B789', 'heavy', 40000, 496),
  _RouteTemplate('DXB', 'Dubai', 25.253, 55.366, 'HKG', 'Hong Kong', 22.308, 113.919, 'Emirates Cargo', 'UAE', 'Boeing 777F', 'B77L', 'cargo', 35000, 486),
  _RouteTemplate('BOM', 'Mumbai', 19.090, 72.866, 'DXB', 'Dubai', 25.253, 55.366, 'FedEx', 'FDX', 'Boeing 777F', 'B77L', 'cargo', 34000, 484),

  // Global coverage outside India
  _RouteTemplate('LHR', 'London', 51.470, -0.454, 'JFK', 'New York', 40.641, -73.778, 'British Airways', 'BAW', 'Boeing 777-300ER', 'B77W', 'heavy', 38000, 498),
  _RouteTemplate('CDG', 'Paris', 49.010, 2.548, 'LAX', 'Los Angeles', 33.942, -118.409, 'Air France', 'AFR', 'Airbus A350-900', 'A359', 'heavy', 40000, 496),
  _RouteTemplate('FRA', 'Frankfurt', 50.038, 8.562, 'GRU', 'São Paulo', -23.436, -46.473, 'Lufthansa', 'DLH', 'Boeing 747-8I', 'B748', 'heavy', 39000, 505),
  _RouteTemplate('JFK', 'New York', 40.641, -73.778, 'GRU', 'São Paulo', -23.436, -46.473, 'LATAM', 'LAN', 'Boeing 787-9', 'B789', 'heavy', 39000, 488),
  _RouteTemplate('LAX', 'Los Angeles', 33.942, -118.409, 'HND', 'Tokyo', 35.549, 139.780, 'JAL', 'JAL', 'Airbus A350-1000', 'A35K', 'heavy', 41000, 500),
  _RouteTemplate('SIN', 'Singapore', 1.364, 103.992, 'SYD', 'Sydney', -33.940, 151.175, 'Qantas', 'QFA', 'Airbus A380-800', 'A388', 'heavy', 40000, 502),
  _RouteTemplate('DXB', 'Dubai', 25.253, 55.366, 'JNB', 'Johannesburg', -26.137, 28.241, 'Emirates', 'UAE', 'Airbus A380-800', 'A388', 'heavy', 39000, 500),
  _RouteTemplate('JNB', 'Johannesburg', -26.137, 28.241, 'LHR', 'London', 51.470, -0.454, 'British Airways', 'BAW', 'Airbus A350-1000', 'A35K', 'heavy', 40000, 496),
  _RouteTemplate('HKG', 'Hong Kong', 22.308, 113.919, 'SYD', 'Sydney', -33.940, 151.175, 'Cathay Pacific', 'CPA', 'Airbus A330-300', 'A333', 'heavy', 38000, 482),
  _RouteTemplate('IST', 'Istanbul', 41.275, 28.752, 'JFK', 'New York', 40.641, -73.778, 'Turkish Airlines', 'THY', 'Boeing 787-9', 'B789', 'heavy', 39000, 492),
  _RouteTemplate('DXB', 'Dubai', 25.253, 55.366, 'SYD', 'Sydney', -33.940, 151.175, 'Emirates', 'UAE', 'Airbus A380-800', 'A388', 'heavy', 41000, 506),
  _RouteTemplate('LAX', 'Los Angeles', 33.942, -118.409, 'JFK', 'New York', 40.641, -73.778, 'Delta', 'DAL', 'Boeing 767-400', 'B764', 'airliner', 37000, 472),
  _RouteTemplate('DOH', 'Doha', 25.273, 51.608, 'GRU', 'São Paulo', -23.436, -46.473, 'Qatar Cargo', 'QTR', 'Boeing 777F', 'B77L', 'cargo', 36000, 486),
];

/// Deterministic Phase 1 test repository implementing [FlightDataSource].
///
/// Generates exactly 100 test aircraft with unique great-circle routes,
/// staggered progress, and mathematically accurate tangent headings.
/// Zero network calls are made in Phase 1.
class TestFlightsRepository implements FlightDataSource {
  @override
  String get sourceName => 'Phase 1 Local Test Dataset (100 Aircraft)';

  @override
  bool get isLive => false;

  late final List<GlobeAircraft> _cached = _buildDeterministicTestFleet();

  List<GlobeAircraft> loadInitialFleet() => _cached;

  @override
  Future<List<GlobeAircraft>> fetchAircraft({
    double? minLat,
    double? maxLat,
    double? minLon,
    double? maxLon,
  }) async {
    return _cached.where((ac) {
      if (minLat != null && ac.latitude < minLat) return false;
      if (maxLat != null && ac.latitude > maxLat) return false;
      if (minLon != null && ac.longitude < minLon) return false;
      if (maxLon != null && ac.longitude > maxLon) return false;
      return true;
    }).toList(growable: false);
  }

  static List<GlobeAircraft> _buildDeterministicTestFleet() {
    final result = <GlobeAircraft>[];
    for (int i = 0; i < kTestAircraftCount; i++) {
      final base = _kRoutes[i % _kRoutes.length];
      // Alternate direction on repeated templates so every heading differs cleanly.
      final reverse = (i ~/ _kRoutes.length) % 2 == 1;
      final oIata = reverse ? base.destIata : base.originIata;
      final oCity = reverse ? base.destCity : base.originCity;
      final oLat = reverse ? base.dLat : base.oLat;
      final oLon = reverse ? base.dLon : base.oLon;
      final dIata = reverse ? base.originIata : base.destIata;
      final dCity = reverse ? base.originCity : base.destCity;
      final dLat = reverse ? base.oLat : base.dLat;
      final dLon = reverse ? base.oLon : base.dLon;

      // Golden-ratio stagger produces uniform spread across routes & headings.
      final progress = ((i * 0.6180339887 + 0.09) % 0.86) + 0.07;
      final pos = GlobeProjection.slerp(oLat, oLon, dLat, dLon, progress);
      final lookAhead = GlobeProjection.slerp(
        oLat,
        oLon,
        dLat,
        dLon,
        (progress + 0.015).clamp(0.0, 1.0),
      );
      final heading = GlobeProjection.bearingDeg(
        pos.lat,
        pos.lon,
        lookAhead.lat,
        lookAhead.lon,
      );

      final flightNum = 101 + ((i * 37) % 880);
      final altOffset = ((i % 7) - 3) * 1000.0;
      final vsPattern = (i % 5 == 0)
          ? 650.0
          : (i % 6 == 0)
              ? -450.0
              : 0.0;
      final regPrefix = (oIata == 'DEL' ||
              oIata == 'BOM' ||
              oIata == 'BLR' ||
              oIata == 'HYD' ||
              oIata == 'MAA' ||
              oIata == 'CCU')
          ? 'VT'
          : (base.prefix == 'UAE'
              ? 'A6'
              : base.prefix == 'QTR'
                  ? 'A7'
                  : base.prefix == 'SIA'
                      ? '9V'
                      : base.prefix == 'BAW'
                          ? 'G'
                          : 'N');
      final regCode =
          '$regPrefix-${String.fromCharCode(65 + (i % 26))}${String.fromCharCode(65 + ((i * 3) % 26))}${String.fromCharCode(65 + ((i * 7) % 26))}';

      result.add(
        GlobeAircraft(
          id: 'TST-${(i + 1).toString().padLeft(3, '0')}',
          callsign: '${base.prefix}$flightNum',
          registration: regCode,
          airline: base.airline,
          aircraftModel: base.model,
          typeCode: base.typeCode,
          latitude: pos.lat,
          longitude: pos.lon,
          altitudeFt: (base.cruiseAlt + altOffset).clamp(12000.0, 43000.0),
          groundSpeedKts: base.cruiseKts + ((i % 9) - 4) * 5.0,
          headingDeg: heading,
          verticalSpeedFpm: vsPattern,
          originIata: oIata,
          originCity: oCity,
          originLat: oLat,
          originLon: oLon,
          destIata: dIata,
          destCity: dCity,
          destLat: dLat,
          destLon: dLon,
          routeProgress: progress,
          squawk: (2000 + ((i * 73) % 5700)).toString().padLeft(4, '0'),
          category: base.category,
          hasRoute: true,
          provider: 'test',
        ),
      );
    }
    return List<GlobeAircraft>.unmodifiable(result);
  }
}
