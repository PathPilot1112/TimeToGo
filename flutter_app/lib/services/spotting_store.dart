import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class SpottedEntry {
  final String icao24;
  final String callsign;
  final String? registration;
  final String? typeCode;
  final String? airline;
  final String? specialLivery;
  final int spottedAtMs;

  const SpottedEntry({
    required this.icao24,
    required this.callsign,
    this.registration,
    this.typeCode,
    this.airline,
    this.specialLivery,
    required this.spottedAtMs,
  });

  Map<String, dynamic> toJson() => {
        'icao24': icao24,
        'callsign': callsign,
        'registration': registration,
        'typeCode': typeCode,
        'airline': airline,
        'specialLivery': specialLivery,
        'spottedAtMs': spottedAtMs,
      };

  factory SpottedEntry.fromJson(Map<String, dynamic> j) => SpottedEntry(
        icao24: (j['icao24'] as String? ?? '').toLowerCase(),
        callsign: j['callsign'] as String? ?? '',
        registration: j['registration'] as String?,
        typeCode: j['typeCode'] as String?,
        airline: j['airline'] as String?,
        specialLivery: j['specialLivery'] as String?,
        spottedAtMs: (j['spottedAtMs'] as num?)?.toInt() ?? 0,
      );
}

/// Persists favorite aircraft, favorite airlines, and recently spotted aircraft locally.
class SpottingStore extends ChangeNotifier {
  static const _kFavAircraft = 'spotting_fav_aircraft';
  static const _kFavAirlines = 'spotting_fav_airlines';
  static const _kRecentSpots = 'spotting_recent_spots';

  final Set<String> favoriteAircraft = {}; // uppercase registration or ICAO24
  final Set<String> favoriteAirlines = {}; // uppercase ICAO prefix (e.g. AIC, IGO, UAE)
  final List<SpottedEntry> recentSpots = [];
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      favoriteAircraft.addAll(prefs.getStringList(_kFavAircraft) ?? const []);
      favoriteAirlines.addAll(prefs.getStringList(_kFavAirlines) ?? const []);
      final rawRecent = prefs.getString(_kRecentSpots);
      if (rawRecent != null && rawRecent.isNotEmpty) {
        final list = jsonDecode(rawRecent) as List<dynamic>;
        recentSpots
          ..clear()
          ..addAll(list.map((e) => SpottedEntry.fromJson(e as Map<String, dynamic>)));
      }
      notifyListeners();
    } catch (_) {}
  }

  bool isFavoriteAircraft(String? regOrIcao) {
    final key = regOrIcao?.trim().toUpperCase() ?? '';
    return key.isNotEmpty && favoriteAircraft.contains(key);
  }

  bool isFavoriteAirline(String? airlineIcao) {
    final key = airlineIcao?.trim().toUpperCase() ?? '';
    return key.isNotEmpty && favoriteAirlines.contains(key);
  }

  Future<void> toggleFavoriteAircraft(String regOrIcao) async {
    final key = regOrIcao.trim().toUpperCase();
    if (key.isEmpty) return;
    if (!favoriteAircraft.add(key)) {
      favoriteAircraft.remove(key);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kFavAircraft, favoriteAircraft.toList());
  }

  Future<void> toggleFavoriteAirline(String airlineIcao) async {
    final key = airlineIcao.trim().toUpperCase();
    if (key.isEmpty) return;
    if (!favoriteAirlines.add(key)) {
      favoriteAirlines.remove(key);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kFavAirlines, favoriteAirlines.toList());
  }

  Future<void> recordSpot(SpottedEntry entry) async {
    recentSpots.removeWhere((e) => e.icao24 == entry.icao24);
    recentSpots.insert(0, entry);
    if (recentSpots.length > 40) {
      recentSpots.removeRange(40, recentSpots.length);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kRecentSpots,
      jsonEncode(recentSpots.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearRecent() async {
    recentSpots.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kRecentSpots);
  }
}
