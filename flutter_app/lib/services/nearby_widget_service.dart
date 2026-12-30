import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../utils/aircraft_shapes.dart';
import '../utils/geo_utils.dart';

/// Syncs the closest live departing (climbing) and arriving (descending) flights
/// into Android's `FlutterSharedPreferences` and triggers an immediate home/lock
/// screen `AppWidgetManager` refresh via [MethodChannel].
class NearbyWidgetService {
  static const MethodChannel _channel = MethodChannel('com.example.timetogo/widget');

  static const String _kDepCallsign = 'widget_dep_callsign';
  static const String _kDepInfo = 'widget_dep_info';
  static const String _kArrCallsign = 'widget_arr_callsign';
  static const String _kArrInfo = 'widget_arr_info';
  static const String _kUpdatedAt = 'widget_updated_at';
  static const String _kLocationLabel = 'widget_location_label';
  static const String _kLastLat = 'widget_last_lat';
  static const String _kLastLon = 'widget_last_lon';

  Future<void> syncNearbyFlights({
    required List<AircraftState> states,
    required double refLat,
    required double refLon,
    String? locationLabel,
    Map<String, AircraftMeta> metaByIcao = const {},
  }) async {
    if (kIsWeb) return;
    try {
      final airborne = <({AircraftState ac, double distKm, double altFt, double vsFpm})>[];
      for (final ac in states) {
        if (ac.onGround || ac.latitude == null || ac.longitude == null) continue;
        final dKm = haversineKm(refLat, refLon, ac.latitude!, ac.longitude!);
        if (dKm > 160) continue;
        final altM = ac.baroAltitude ?? ac.geoAltitude ?? 0;
        final altFt = altM * 3.28084;
        final vsFpm = (ac.verticalRate ?? 0) * 196.85;
        airborne.add((ac: ac, distKm: dKm, altFt: altFt, vsFpm: vsFpm));
      }

      // Prefer low-altitude climbing flights for departures, descending for arrivals.
      final climbing = airborne
          .where((e) => e.vsFpm >= 180 && e.altFt <= 24000)
          .toList()
        ..sort((a, b) => a.distKm.compareTo(b.distKm));
      final descending = airborne
          .where((e) => e.vsFpm <= -180 && e.altFt <= 24000)
          .toList()
        ..sort((a, b) => a.distKm.compareTo(b.distKm));

      // Fallback to nearest climbing/descending or nearest airborne if none below FL240.
      final fallbackAll = List.of(airborne)..sort((a, b) => a.distKm.compareTo(b.distKm));
      final depPick = climbing.isNotEmpty
          ? climbing.first
          : fallbackAll.where((e) => e.vsFpm > 0).firstOrNull ?? fallbackAll.firstOrNull;
      final arrPick = descending.isNotEmpty
          ? descending.first
          : fallbackAll
              .where((e) => e.vsFpm < 0 && e.ac.icao24 != depPick?.ac.icao24)
              .firstOrNull ??
          fallbackAll.where((e) => e.ac.icao24 != depPick?.ac.icao24).firstOrNull;

      String formatCallsign(AircraftState ac) {
        final meta = metaByIcao[ac.icao24.toLowerCase()];
        final type = (ac.typeCode ?? meta?.typeCode ?? '').trim();
        return type.isNotEmpty ? '${ac.displayName}  •  $type' : ac.displayName;
      }

      String formatInfo(
        ({AircraftState ac, double distKm, double altFt, double vsFpm}) item,
      ) {
        final alt = '${math.max(0, (item.altFt / 100).round() * 100)} ft';
        final spdKts = item.ac.velocity != null ? '${(item.ac.velocity! * 1.94384).round()} kt' : '-- kt';
        final vs = item.vsFpm >= 0
            ? '+${item.vsFpm.round()} fpm'
            : '${item.vsFpm.round()} fpm';
        return '${item.distKm.toStringAsFixed(0)} km • $alt • $spdKts • $vs';
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kLastLat, refLat);
      await prefs.setDouble(_kLastLon, refLon);
      await prefs.setString(
        _kLocationLabel,
        (locationLabel?.trim().isNotEmpty == true) ? locationLabel!.trim() : 'Nearby Radar',
      );
      await prefs.setString(_kUpdatedAt, DateFormat('HH:mm').format(DateTime.now()));

      if (depPick != null) {
        await prefs.setString(_kDepCallsign, formatCallsign(depPick.ac));
        await prefs.setString(_kDepInfo, formatInfo(depPick));
      } else {
        await prefs.setString(_kDepCallsign, 'No nearby takeoff detected');
        await prefs.setString(_kDepInfo, 'Within 160 km • Tap refresh or open Radar');
      }

      if (arrPick != null) {
        await prefs.setString(_kArrCallsign, formatCallsign(arrPick.ac));
        await prefs.setString(_kArrInfo, formatInfo(arrPick));
      } else {
        await prefs.setString(_kArrCallsign, 'No nearby landing detected');
        await prefs.setString(_kArrInfo, 'Within 160 km • Tap refresh or open Radar');
      }

      await _channel.invokeMethod<void>('updateWidget');
    } on MissingPluginException {
      // Non-Android platforms (iOS/desktop) safely ignore.
    } catch (_) {
      // Never break live radar refresh if widget IPC fails.
    }
  }

  /// Opens the native Android "Add to Home Screen" pin prompt (Android 8+).
  Future<bool> requestPinWidget() async {
    if (kIsWeb) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('pinWidget');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
