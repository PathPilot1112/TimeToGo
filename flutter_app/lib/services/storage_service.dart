import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class StorageService {
  static const String _passesKey = 'timetogo.boardingPasses.v1';
  static const String _offlineKey = 'timetogo.offlineFlights.v1';

  Future<List<BoardingPass>> loadPasses() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_passesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(BoardingPass.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePasses(List<BoardingPass> passes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _passesKey,
      jsonEncode(passes.map((p) => p.toJson()).toList()),
    );
  }

  Future<List<CachedOfflineFlight>> loadOfflineFlights() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_offlineKey) ?? const [];
    final out = <CachedOfflineFlight>[];
    for (final raw in list) {
      try {
        out.add(CachedOfflineFlight.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // Ignore malformed entry
      }
    }
    return out;
  }

  Future<void> saveOfflineFlights(List<CachedOfflineFlight> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _offlineKey,
      items.take(12).map((i) => i.encode()).toList(),
    );
  }
}
