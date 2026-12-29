import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../data/rail_stations.dart';

class WikimediaPhoto {
  final String? url;
  final String? credit;
  final String? license;
  const WikimediaPhoto({this.url, this.credit, this.license});
}

class OsmStation {
  final String id;
  final String name;
  final double lat;
  final double lon;
  final bool isMetro;
  const OsmStation({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    required this.isMetro,
  });
}

class LokoTrainHit {
  final String number;
  final String name;
  final String? from;
  final String? to;
  const LokoTrainHit({required this.number, required this.name, this.from, this.to});
}

class LokoBoardRow {
  final String number;
  final String name;
  final String? time;
  final String? platform;
  final String? status;
  const LokoBoardRow({required this.number, required this.name, this.time, this.platform, this.status});
}

class LokoStopEntry {
  final String code;
  final String name;
  final String? scheduledArr;
  final String? expectedArr;
  final String? scheduledDep;
  final String? expectedDep;
  final String? platform;
  final int? delayMin;
  final double? distanceKm;
  final double? lat;
  final double? lon;
  final bool passed;
  final bool isCurrent;

  const LokoStopEntry({
    required this.code,
    required this.name,
    this.scheduledArr,
    this.expectedArr,
    this.scheduledDep,
    this.expectedDep,
    this.platform,
    this.delayMin,
    this.distanceKm,
    this.lat,
    this.lon,
    required this.passed,
    required this.isCurrent,
  });

  LokoStopEntry copyWith({bool? isCurrent}) => LokoStopEntry(
        code: code,
        name: name,
        scheduledArr: scheduledArr,
        expectedArr: expectedArr,
        scheduledDep: scheduledDep,
        expectedDep: expectedDep,
        platform: platform,
        delayMin: delayMin,
        distanceKm: distanceKm,
        lat: lat,
        lon: lon,
        passed: passed,
        isCurrent: isCurrent ?? this.isCurrent,
      );
}

class LokoLiveStatusParsed {
  final String trainNumber;
  final String trainName;
  final String journeyDate;
  final String? runningStatus;
  final String? positionText;
  final String? currentStationCode;
  final String? currentStationName;
  final double? currentLat;
  final double? currentLon;
  final String? nextStationCode;
  final String? nextStationName;
  final String? nextExpectedTime;
  final int? delayMin;
  final String? platform;
  final String? originCode;
  final String? originName;
  final String? destCode;
  final String? destName;
  final List<LokoStopEntry> stops;
  final String? updatedAt;

  const LokoLiveStatusParsed({
    required this.trainNumber,
    required this.trainName,
    required this.journeyDate,
    this.runningStatus,
    this.positionText,
    this.currentStationCode,
    this.currentStationName,
    this.currentLat,
    this.currentLon,
    this.nextStationCode,
    this.nextStationName,
    this.nextExpectedTime,
    this.delayMin,
    this.platform,
    this.originCode,
    this.originName,
    this.destCode,
    this.destName,
    required this.stops,
    this.updatedAt,
  });
}

class LokoBlockedException implements Exception {
  final String message;
  final String? unblockUrl;
  const LokoBlockedException(this.message, [this.unblockUrl]);

  @override
  String toString() => message;
}

class LiveExtractedTrain {
  final LokoLiveStatusParsed status;
  final double lat;
  final double lon;
  final int dayOffset;

  const LiveExtractedTrain({
    required this.status,
    required this.lat,
    required this.lon,
    this.dayOffset = 0,
  });
}

class _LokoScheduleStop {
  final String code;
  final String name;
  final String? arrTime;
  final String? depTime;
  final double? distanceKm;
  final String? platform;
  final double? lat;
  final double? lon;
  final bool isStop;

  const _LokoScheduleStop({
    required this.code,
    required this.name,
    this.arrTime,
    this.depTime,
    this.distanceKm,
    this.platform,
    this.lat,
    this.lon,
    required this.isStop,
  });
}

class _LokoTrainSchedule {
  final String trainNumber;
  final String trainName;
  final String? fromStn;
  final String? toStn;
  final List<_LokoScheduleStop> stations;

  const _LokoTrainSchedule({
    required this.trainNumber,
    required this.trainName,
    this.fromStn,
    this.toStn,
    required this.stations,
  });
}

/// Direct client-side Loko API + Wikimedia Commons + OSM Overpass helper.
/// Note: Loko requires visible attribution "Train data by Loko" linking to https://loko.devh.in
class LokoService {
  static const String _lokoBase = 'https://lokox.devh.in/api/v1';
  static const Map<String, String> _lokoHeaders = {
    'Accept': 'application/json',
    'Origin': 'https://timetogo.app',
  };

  final Map<String, WikimediaPhoto> _photoCache = {};
  final Map<String, List<OsmStation>> _stationCache = {};
  final Map<String, String> _resolvedStations = {};
  final Map<String, String> _resolvedTrains = {};
  final Map<String, _LokoTrainSchedule> _scheduleCache = {};

  static const Map<String, List<double>> cityBbox = {
    'delhi': [28.40, 76.84, 28.88, 77.35],
    'mumbai': [18.88, 72.76, 19.30, 73.06],
    'bengaluru': [12.82, 77.45, 13.12, 77.78],
    'hyderabad': [17.28, 78.32, 17.56, 78.64],
    'chennai': [12.88, 80.10, 13.20, 80.33],
    'kochi': [9.88, 76.22, 10.14, 76.42],
    'pune': [18.42, 73.74, 18.66, 73.98],
    'jaipur': [26.78, 75.68, 27.02, 75.94],
    'ahmedabad': [22.92, 72.46, 23.14, 72.68],
  };

  static String istDateIso([int daysAgo = 0]) {
    final ist = DateTime.now()
        .toUtc()
        .add(const Duration(hours: 5, minutes: 30))
        .subtract(Duration(days: daysAgo));
    return ist.toIso8601String().substring(0, 10);
  }

  String? _formatIsoClock(String? val) {
    if (val == null) return null;
    final trimmed = val.trim();
    if (trimmed.isEmpty) return null;
    final isoMatch = RegExp(r'T(\d{2}:\d{2})').firstMatch(trimmed);
    if (isoMatch != null) return isoMatch.group(1);
    final hmMatch = RegExp(r'^(\d{1,2}:\d{2})').firstMatch(trimmed);
    if (hmMatch != null) return hmMatch.group(1);
    return trimmed;
  }

  List<Map<String, dynamic>> _asList(dynamic payload) {
    if (payload is List) {
      return payload.whereType<Map<String, dynamic>>().toList();
    }
    if (payload is Map<String, dynamic>) {
      for (final k in const ['data', 'results', 'trains', 'stations', 'board', 'departures', 'items', 'days_schedule']) {
        final v = payload[k];
        if (v is List) return v.whereType<Map<String, dynamic>>().toList();
        if (v is Map<String, dynamic>) {
          final inner = _asList(v);
          if (inner.isNotEmpty) return inner;
        }
      }
    }
    return const [];
  }

  String? _pick(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
      if (v is num) return v.toString();
    }
    return null;
  }

  dynamic _decodeLokoJson(http.Response resp, String fallbackMsg) {
    final text = resp.body;
    if (RegExp(r'have a nice day!|blocked\?|loko\.devh\.in/unblock', caseSensitive: false).hasMatch(text)) {
      final m = RegExp(r'''https?://[^\s"'<>]+unblock[^\s"'<>]*''', caseSensitive: false).firstMatch(text);
      throw LokoBlockedException(
        'Loko temporarily rate-limited or blocked this network IP. Complete verification on Loko or wait a moment.',
        m?.group(0) ?? 'https://loko.devh.in/docs#access',
      );
    }
    if (resp.statusCode == 429) {
      throw Exception('Loko rate limit reached. Wait a few seconds and retry.');
    }
    if (resp.statusCode != 200) {
      throw Exception('$fallbackMsg (HTTP ${resp.statusCode})');
    }
    try {
      return jsonDecode(text);
    } catch (_) {
      throw Exception(fallbackMsg);
    }
  }

  Future<void> _resolveNames(List<String> stationCodes, [List<String> trainNumbers = const []]) async {
    final reqStns = stationCodes
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty && !_resolvedStations.containsKey(s))
        .toSet()
        .take(60)
        .toList();
    final reqTrains = trainNumbers
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty && !_resolvedTrains.containsKey(t))
        .toSet()
        .take(60)
        .toList();
    if (reqStns.isEmpty && reqTrains.isEmpty) return;

    try {
      final resp = await http
          .post(
            Uri.parse('$_lokoBase/resolve/names'),
            headers: {..._lokoHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode({
              'request_stations': reqStns,
              'request_trains': reqTrains,
            }),
          )
          .timeout(const Duration(seconds: 8));
      final json = _decodeLokoJson(resp, 'Resolve names failed');
      if (json is Map<String, dynamic>) {
        final stnMap = (json['stations'] ?? json['station_names'] ?? json);
        if (stnMap is Map<String, dynamic>) {
          for (final entry in stnMap.entries) {
            final k = entry.key.toUpperCase();
            if (entry.value is String && (entry.value as String).trim().isNotEmpty && reqStns.contains(k)) {
              _resolvedStations[k] = (entry.value as String).trim();
            }
          }
        }
        final trnMap = (json['trains'] ?? json['train_names']);
        if (trnMap is Map<String, dynamic>) {
          for (final entry in trnMap.entries) {
            if (entry.value is String && (entry.value as String).trim().isNotEmpty) {
              _resolvedTrains[entry.key.trim()] = (entry.value as String).trim();
            }
          }
        }
      }
    } catch (_) {
      // Non-fatal enrichment
    }
  }

  Future<List<LokoTrainHit>> searchTrain(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final uri = Uri.parse('$_lokoBase/search/train').replace(queryParameters: {'q': q});
    final resp = await http.get(uri, headers: _lokoHeaders).timeout(const Duration(seconds: 9));
    final json = _decodeLokoJson(resp, 'Loko train search failed');
    final out = <LokoTrainHit>[];
    for (final m in _asList(json)) {
      var number = _pick(m, const ['trainNumber', 'train_number', 'train_no', 'number', 'trainNo', 'code']) ?? '';
      var name = _pick(m, const ['trainName', 'train_name', 'name', 'title']) ?? '';
      // Loko /search/train returns [{ "12957": "Swarna Jayanti Rajdhani Express" }]
      if (number.isEmpty) {
        for (final entry in m.entries) {
          if (RegExp(r'^\d{4,5}$').hasMatch(entry.key.trim()) && entry.value is String && (entry.value as String).trim().isNotEmpty) {
            number = entry.key.trim();
            name = (entry.value as String).trim();
            break;
          }
        }
      }
      if (number.isEmpty && name.isEmpty) continue;
      out.add(LokoTrainHit(
        number: number,
        name: name.isNotEmpty ? name : 'Train',
        from: _pick(m, const ['source', 'from_name', 'from', 'origin', 'srcName', 'from_code']),
        to: _pick(m, const ['destination', 'to_name', 'to', 'destName', 'to_code']),
      ));
    }
    return out;
  }

  Future<List<LokoBoardRow>> stationBoard(String code, {int limit = 16}) async {
    final clean = code.trim().toUpperCase();
    final uri = Uri.parse('$_lokoBase/station/$clean/board?show=all&hours=6&limit=$limit');
    final resp = await http.get(uri, headers: _lokoHeaders).timeout(const Duration(seconds: 10));
    final json = _decodeLokoJson(resp, 'Station board unavailable ($clean)');
    return _asList(json).map((m) {
      final depIso = _pick(m, const ['departs_at', 'expectedDeparture', 'etd', 'scheduledDeparture', 'std', 'arrives_at', 'time']);
      final dMin = _pickNum(m, const ['delay_min', 'delayMin', 'delayMinutes', 'typical_delay_min']);
      final statusStr = dMin != null
          ? (dMin.round() <= 1 ? 'On time' : '+${dMin.round()} min')
          : _pick(m, const ['delay', 'status', 'notice']);
      final pf = _pick(m, const ['platform', 'pf', 'platformNo']);
      return LokoBoardRow(
        number: _pick(m, const ['train_no', 'trainNumber', 'train_number', 'number', 'trainNo']) ?? '—',
        name: _pick(m, const ['train_name', 'trainName', 'name']) ?? 'Express',
        time: _formatIsoClock(depIso),
        platform: (pf != null && pf != '0') ? pf : null,
        status: statusStr,
      );
    }).toList();
  }

  double? _pickNum(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is num && v.isFinite) return v.toDouble();
      if (v is String) {
        final match = RegExp(r'-?\d+(\.\d+)?').firstMatch(v);
        if (match != null) {
          final parsed = double.tryParse(match.group(0)!);
          if (parsed != null && parsed.isFinite) return parsed;
        }
      }
    }
    return null;
  }

  bool _pickBool(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      if (m[k] is bool) return m[k] as bool;
      if (m[k] == 1) return true;
    }
    return false;
  }

  String? _extractPlatform(Map<String, dynamic> m) {
    final direct = _pick(m, const ['platform', 'platform_number', 'platformNo', 'pf']);
    if (direct != null && direct != '0') return direct;
    final pfInfo = m['platform_info'];
    if (pfInfo is List && pfInfo.isNotEmpty && pfInfo.first is Map<String, dynamic>) {
      final pf = _pick(pfInfo.first as Map<String, dynamic>, const ['platform_number', 'platform']);
      if (pf != null && pf != '0') return pf;
    }
    return null;
  }

  Future<_LokoTrainSchedule?> _fetchTrainSchedule(String trainNumber) async {
    final num = trainNumber.trim();
    if (num.isEmpty) return null;
    if (_scheduleCache.containsKey(num)) return _scheduleCache[num];
    try {
      final resp = await http
          .post(
            Uri.parse('$_lokoBase/train/schedule'),
            headers: {..._lokoHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode({'train': num}),
          )
          .timeout(const Duration(seconds: 9));
      final decoded = _decodeLokoJson(resp, 'Schedule unavailable for $num');
      if (decoded is! Map<String, dynamic>) return null;
      final root = decoded['data'] is Map<String, dynamic> ? decoded['data'] as Map<String, dynamic> : decoded;
      final rawStns = _asList(root['stations']).isNotEmpty ? _asList(root['stations']) : _asList(root['route']);
      final stations = <_LokoScheduleStop>[];
      for (final st in rawStns) {
        final code = (_pick(st, const ['code', 'station_code', 'stationCode']) ?? '').toUpperCase();
        final name = _pick(st, const ['name', 'station_name', 'stationName']) ?? '';
        final arr = _pick(st, const ['arr_time', 'arr', 'arrival']);
        final dep = _pick(st, const ['dep_time', 'dep', 'departure']);
        final lat = _pickNum(st, const ['lat', 'latitude']);
        final lon = _pickNum(st, const ['lng', 'lon', 'longitude']);
        final isStop = st['is_stop'] is bool
            ? st['is_stop'] as bool
            : (st['stops'] is bool ? st['stops'] as bool : true);
        if (code.isNotEmpty && name.isNotEmpty) {
          _resolvedStations[code] = name;
        }
        stations.add(_LokoScheduleStop(
          code: code,
          name: name,
          arrTime: (arr != null && arr != '00:00') ? arr : null,
          depTime: (dep != null && dep != '00:00') ? dep : null,
          distanceKm: _pickNum(st, const ['distance_km', 'distance', 'km']),
          platform: _extractPlatform(st),
          lat: (lat != null && lat >= 5 && lat <= 38) ? lat : null,
          lon: (lon != null && lon >= 66 && lon <= 99) ? lon : null,
          isStop: isStop,
        ));
      }
      final sched = _LokoTrainSchedule(
        trainNumber: _pick(root, const ['train_number', 'trainNumber']) ?? num,
        trainName: _pick(root, const ['train_name', 'trainName', 'name']) ?? 'Train $num',
        fromStn: _pick(root, const ['from_stn', 'source_station', 'from']),
        toStn: _pick(root, const ['to_stn', 'destination_station', 'to']),
        stations: stations,
      );
      _resolvedTrains[sched.trainNumber] = sched.trainName;
      _scheduleCache[num] = sched;
      return sched;
    } on LokoBlockedException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  LokoLiveStatusParsed _parseStatusMap(
    String num,
    String date,
    Map<String, dynamic> payload,
    _LokoTrainSchedule? schedule,
  ) {
    final root = payload['data'] is Map<String, dynamic> ? payload['data'] as Map<String, dynamic> : payload;
    final currentObj = root['current_station'] is Map<String, dynamic>
        ? root['current_station'] as Map<String, dynamic>
        : (root['currentStation'] is Map<String, dynamic> ? root['currentStation'] as Map<String, dynamic> : null);

    final schedByCode = <String, _LokoScheduleStop>{};
    if (schedule != null) {
      for (final s in schedule.stations) {
        if (s.code.isNotEmpty) schedByCode[s.code] = s;
      }
    }

    var rawRows = _asList(root['days_schedule']);
    if (rawRows.isEmpty) rawRows = _asList(root['stops']);
    if (rawRows.isEmpty) rawRows = _asList(root['route']);
    if (rawRows.isEmpty) rawRows = _asList(root['stations']);
    if (rawRows.isEmpty) rawRows = _asList(root['stoppages']);

    var currentCode = (_pick(root, const ['curStn', 'current_station_code', 'currentStationCode', 'stnCode']) ??
            (currentObj != null ? _pick(currentObj, const ['code', 'station_code', 'stationCode', 'stnCode']) : null) ??
            (root['current_station'] is String ? (root['current_station'] as String).trim() : null))
        ?.toUpperCase();

    var currentName = _pick(root, const ['current_station_name', 'currentStationName']) ??
        (currentObj != null ? _pick(currentObj, const ['name', 'station_name', 'stationName']) : null) ??
        (currentCode != null
            ? (schedByCode[currentCode]?.name ?? _resolvedStations[currentCode] ?? lookupRailStation(currentCode)?.name)
            : null);

    final hasRealStopFlags = rawRows.any((r) => r['stops'] == true || r['is_stop'] == true);
    final departedCurStn = root['departedCurStn'] is bool ? root['departedCurStn'] as bool : null;

    double? curRowLat;
    double? curRowLon;
    String? curRowPlatform;
    double? curRowDelay;
    String? passedUntilCode;

    for (final r in rawRows) {
      final code = (_pick(r, const ['station_code', 'stationCode', 'code', 'stnCode']) ?? '').toUpperCase();
      final rowDep = _pickBool(r, const ['departed', 'passed', 'has_passed', 'hasPassed', 'visited']);
      if (rowDep && code.isNotEmpty) passedUntilCode = code;
      if (currentCode != null && code == currentCode) {
        final rLat = _pickNum(r, const ['lat', 'latitude']);
        final rLon = _pickNum(r, const ['lng', 'lon', 'longitude']);
        if (rLat != null && rLat >= 5 && rLat <= 38) curRowLat = rLat;
        if (rLon != null && rLon >= 66 && rLon <= 99) curRowLon = rLon;
        curRowPlatform = _extractPlatform(r);
        curRowDelay = _pickNum(r, const ['delay_in_arrival', 'delay_in_departure', 'delay_min', 'delayMin', 'delay']);
      }
    }

    final filteredRows = hasRealStopFlags
        ? rawRows.where((r) => r['stops'] != false && r['is_stop'] != false).toList()
        : rawRows;

    var stops = <LokoStopEntry>[];
    for (final st in filteredRows) {
      final code = (_pick(st, const ['station_code', 'stationCode', 'code', 'stnCode']) ?? '').toUpperCase();
      final sched = schedByCode[code];
      final name = _pick(st, const ['station_name', 'stationName', 'name']) ??
          (sched != null && sched.name.isNotEmpty ? sched.name : null) ??
          _resolvedStations[code] ??
          lookupRailStation(code)?.name ??
          (code.isNotEmpty ? code : 'Station');
      final statusStr = (_pick(st, const ['status', 'state']) ?? '').toLowerCase();
      final isCurrent = _pickBool(st, const ['is_current', 'isCurrent', 'current']) ||
          statusStr.contains('current') ||
          (currentCode != null && currentCode.isNotEmpty && code == currentCode);
      final passed = _pickBool(st, const ['departed', 'passed', 'has_passed', 'hasPassed', 'visited']) ||
          statusStr.contains('passed') ||
          statusStr.contains('departed') ||
          statusStr.contains('completed');
      final dNum = _pickNum(st, const [
        'delay_in_arrival',
        'delay_in_departure',
        'delay_min',
        'delayMin',
        'delay',
        'arrival_delay',
        'dep_delay',
        'delayMinutes'
      ]);
      final lat = _pickNum(st, const ['lat', 'latitude']) ?? sched?.lat ?? lookupRailStation(code)?.lat;
      final lon = _pickNum(st, const ['lng', 'lon', 'longitude']) ?? sched?.lon ?? lookupRailStation(code)?.lon;
      stops.add(LokoStopEntry(
        code: code,
        name: name,
        scheduledArr: _pick(st, const ['sch_arrival_time', 'scheduled_arrival', 'scheduledArrival', 'sta', 'sch_arr', 'arrival_planned']) ?? sched?.arrTime,
        expectedArr: _pick(st, const ['actual_arrival_time', 'expected_arrival', 'expectedArrival', 'actual_arrival', 'eta', 'act_arr', 'arrival_actual']),
        scheduledDep: _pick(st, const ['sch_departure_time', 'scheduled_departure', 'scheduledDeparture', 'std', 'sch_dep', 'departure_planned']) ?? sched?.depTime,
        expectedDep: _pick(st, const ['actual_departure_time', 'expected_departure', 'expectedDeparture', 'actual_departure', 'etd', 'act_dep', 'departure_actual']),
        platform: _extractPlatform(st) ?? sched?.platform,
        delayMin: dNum?.round(),
        distanceKm: _pickNum(st, const ['distance', 'distance_km', 'distanceKm', 'dist']) ?? sched?.distanceKm,
        lat: (lat != null && lat >= 5 && lat <= 38) ? lat : null,
        lon: (lon != null && lon >= 66 && lon <= 99) ? lon : null,
        passed: passed,
        isCurrent: isCurrent,
      ));
    }

    // Fallback to static timetable stops if days_schedule was omitted (e.g. not_started / cancelled)
    if (stops.isEmpty && schedule != null && schedule.stations.isNotEmpty) {
      stops = schedule.stations
          .where((s) => s.isStop)
          .map((s) => LokoStopEntry(
                code: s.code,
                name: s.name.isNotEmpty ? s.name : s.code,
                scheduledArr: s.arrTime,
                scheduledDep: s.depTime,
                platform: s.platform,
                distanceKm: s.distanceKm,
                lat: s.lat ?? lookupRailStation(s.code)?.lat,
                lon: s.lon ?? lookupRailStation(s.code)?.lon,
                passed: false,
                isCurrent: currentCode != null && s.code == currentCode,
              ))
          .toList();
    }

    var currentIdx = stops.indexWhere((s) => s.isCurrent);
    if (currentIdx == -1 && stops.isNotEmpty) {
      var lastPassed = -1;
      for (var i = 0; i < stops.length; i++) {
        if (stops[i].passed || (passedUntilCode != null && stops[i].code == passedUntilCode)) {
          lastPassed = i;
        }
      }
      if (lastPassed >= 0) {
        currentIdx = lastPassed;
        stops[currentIdx] = stops[currentIdx].copyWith(isCurrent: true);
      }
    }
    if (currentIdx >= 0) {
      for (var i = 0; i < currentIdx; i++) {
        if (!stops[i].passed) {
          stops[i] = LokoStopEntry(
            code: stops[i].code,
            name: stops[i].name,
            scheduledArr: stops[i].scheduledArr,
            expectedArr: stops[i].expectedArr,
            scheduledDep: stops[i].scheduledDep,
            expectedDep: stops[i].expectedDep,
            platform: stops[i].platform,
            delayMin: stops[i].delayMin,
            distanceKm: stops[i].distanceKm,
            lat: stops[i].lat,
            lon: stops[i].lon,
            passed: true,
            isCurrent: stops[i].isCurrent,
          );
        }
      }
      if (currentCode == null && stops[currentIdx].code.isNotEmpty) currentCode = stops[currentIdx].code;
      if (currentName == null && stops[currentIdx].name.isNotEmpty) currentName = stops[currentIdx].name;
    }

    LokoStopEntry? nextStop;
    if (currentIdx >= 0 && currentIdx + 1 < stops.length) {
      nextStop = stops[currentIdx + 1];
    } else {
      for (final s in stops) {
        if (!s.passed && !s.isCurrent) {
          nextStop = s;
          break;
        }
      }
    }
    final originStop = stops.isNotEmpty ? stops.first : null;
    final destStop = stops.length > 1 ? stops.last : null;

    final rootLat = _pickNum(root, const ['lat', 'latitude']) ??
        (currentObj != null ? _pickNum(currentObj, const ['lat', 'latitude']) : null) ??
        curRowLat ??
        (currentIdx >= 0 ? stops[currentIdx].lat : null);
    final rootLon = _pickNum(root, const ['lng', 'lon', 'longitude']) ??
        (currentObj != null ? _pickNum(currentObj, const ['lng', 'lon', 'longitude']) : null) ??
        curRowLon ??
        (currentIdx >= 0 ? stops[currentIdx].lon : null);

    final delayNum = _pickNum(root, const ['delay', 'delay_min', 'delayMin', 'delayMinutes', 'late_min']) ??
        curRowDelay ??
        (currentIdx >= 0 ? stops[currentIdx].delayMin?.toDouble() : null);

    final runningStatus = _pick(root, const ['running_status', 'running status', 'runningStatus', 'status', 'train_status']);
    final originCode = (_pick(root, const ['source_station', 'from_stn', 'source_code', 'origin_code', 'from_code', 'src']) ??
            schedule?.fromStn ??
            originStop?.code)
        ?.toUpperCase();
    final originName = _pick(root, const ['source_name', 'source', 'origin', 'from']) ??
        (originCode != null
            ? (schedByCode[originCode]?.name ?? _resolvedStations[originCode] ?? lookupRailStation(originCode)?.name)
            : null) ??
        originStop?.name;

    final destCode = (_pick(root, const ['destination_station', 'to_stn', 'destination_code', 'dest_code', 'to_code', 'dst']) ??
            schedule?.toStn ??
            destStop?.code)
        ?.toUpperCase();
    final destName = _pick(root, const ['destination_name', 'destination', 'to']) ??
        (destCode != null
            ? (schedByCode[destCode]?.name ?? _resolvedStations[destCode] ?? lookupRailStation(destCode)?.name)
            : null) ??
        destStop?.name;

    var posText = root['position'] is String
        ? (root['position'] as String).trim()
        : _pick(root, const ['position_text', 'current_location', 'currentLocation', 'message', 'status_text']);
    if ((posText == null || posText.isEmpty) && currentCode != null) {
      final stnLabel = currentName ?? currentCode;
      if (runningStatus == 'end') {
        posText = 'Arrived at destination terminal $stnLabel.';
      } else if (departedCurStn == true) {
        posText = nextStop != null ? 'Departed $stnLabel, heading toward ${nextStop.name}.' : 'Departed $stnLabel.';
      } else if (departedCurStn == false) {
        posText = 'At $stnLabel.';
      }
    }

    return LokoLiveStatusParsed(
      trainNumber: _pick(root, const ['train_number', 'trainNumber', 'number', 'trainNo']) ?? schedule?.trainNumber ?? num,
      trainName: _pick(root, const ['train_name', 'trainName', 'name', 'title']) ??
          schedule?.trainName ??
          _resolvedTrains[num] ??
          'Train $num',
      journeyDate: _pick(root, const ['start_date', 'journey_date', 'journeyDate', 'date']) ?? date,
      runningStatus: runningStatus,
      positionText: posText,
      currentStationCode: currentCode,
      currentStationName: currentName,
      currentLat: (rootLat != null && rootLat >= 5 && rootLat <= 38) ? rootLat : null,
      currentLon: (rootLon != null && rootLon >= 66 && rootLon <= 99) ? rootLon : null,
      nextStationCode: nextStop?.code,
      nextStationName: nextStop?.name,
      nextExpectedTime: nextStop?.expectedArr ?? nextStop?.scheduledArr ?? nextStop?.expectedDep ?? nextStop?.scheduledDep,
      delayMin: delayNum?.round(),
      platform: _pick(root, const ['platform', 'current_platform', 'platformNo']) ??
          curRowPlatform ??
          (currentIdx >= 0 ? stops[currentIdx].platform : null),
      originCode: originCode,
      originName: originName,
      destCode: destCode,
      destName: destName,
      stops: stops,
      updatedAt: _pick(root, const ['lastUpdated', 'updated_at', 'updatedAt', 'last_updated']),
    );
  }

  Future<Map<String, dynamic>> _postLiveStatusRaw(String num, String date) async {
    final resp = await http
        .post(
          Uri.parse('$_lokoBase/train/live/status'),
          headers: {..._lokoHeaders, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'train_number': num,
            'date': date,
          }),
        )
        .timeout(const Duration(seconds: 10));
    final decoded = _decodeLokoJson(resp, 'Live status unavailable for $num');
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  Future<LokoLiveStatusParsed> liveStatusParsed(String trainNumber, {int? daysAgo}) async {
    final num = trainNumber.trim();
    final date = istDateIso(daysAgo ?? 0);

    final liveFuture = _postLiveStatusRaw(num, date);
    final schedFuture = _fetchTrainSchedule(num);
    final payload = await liveFuture;
    _LokoTrainSchedule? schedule;
    try {
      schedule = await schedFuture;
    } on LokoBlockedException {
      rethrow;
    } catch (_) {
      schedule = null;
    }

    var parsed = _parseStatusMap(num, date, payload, schedule);
    final rs = (parsed.runningStatus ?? '').toLowerCase();
    if (daysAgo == null && (rs == 'not_started' || rs.contains('not started'))) {
      try {
        final yDate = istDateIso(1);
        final yPayload = await _postLiveStatusRaw(num, yDate);
        final yParsed = _parseStatusMap(num, yDate, yPayload, schedule);
        final yrs = (yParsed.runningStatus ?? '').toLowerCase();
        if (yrs.isNotEmpty && yrs != 'not_started' && !yrs.contains('not started')) {
          parsed = yParsed;
        }
      } catch (_) {}
    }

    return parsed;
  }

  Future<String> liveStatusPretty(String trainNumber) async {
    final parsed = await liveStatusParsed(trainNumber);
    final buf = StringBuffer()
      ..writeln('${parsed.trainNumber} · ${parsed.trainName}')
      ..writeln('Date: ${parsed.journeyDate} · Status: ${parsed.runningStatus ?? 'Live'}');
    if (parsed.currentStationName != null || parsed.currentStationCode != null) {
      buf.writeln(
        'Current: ${parsed.currentStationName ?? ''}${parsed.currentStationCode != null ? ' (${parsed.currentStationCode})' : ''}',
      );
    }
    if (parsed.delayMin != null) {
      buf.writeln(parsed.delayMin! > 0 ? 'Delay: +${parsed.delayMin} min' : 'Delay: On time');
    }
    if (parsed.nextStationName != null) {
      buf.writeln(
        'Next: ${parsed.nextStationName}${parsed.nextExpectedTime != null ? ' · ETA ${parsed.nextExpectedTime}' : ''}',
      );
    }
    if (parsed.stops.isNotEmpty) {
      buf.writeln('Stops: ${parsed.stops.length} scheduled halts');
    }
    if (parsed.positionText != null && parsed.positionText!.isNotEmpty) {
      buf.writeln(parsed.positionText);
    }
    return buf.toString().trim();
  }

  ({double lat, double lon})? resolveTrainPosition(LokoLiveStatusParsed parsed) {
    if (parsed.currentLat != null && parsed.currentLon != null) {
      return (lat: parsed.currentLat!, lon: parsed.currentLon!);
    }
    final curFallback = lookupRailStation(parsed.currentStationCode);
    if (curFallback != null) {
      return (lat: curFallback.lat, lon: curFallback.lon);
    }
    for (var i = parsed.stops.length - 1; i >= 0; i--) {
      final st = parsed.stops[i];
      if (st.isCurrent || st.passed) {
        if (st.lat != null && st.lon != null) {
          return (lat: st.lat!, lon: st.lon!);
        }
        final fb = lookupRailStation(st.code);
        if (fb != null) return (lat: fb.lat, lon: fb.lon);
      }
    }
    final orig = lookupRailStation(parsed.originCode);
    if (orig != null) return (lat: orig.lat, lon: orig.lon);
    final dest = lookupRailStation(parsed.destCode);
    if (dest != null) return (lat: dest.lat, lon: dest.lon);
    return null;
  }

  Future<({List<LiveExtractedTrain> trains, LokoBlockedException? blocked, int totalNetworkRunning})> extractRunningTrains({
    required List<String> trainNumbers,
    bool Function()? isCancelled,
    void Function(LiveExtractedTrain train)? onTrainFound,
    void Function(int checked, int total)? onProgress,
  }) async {
    try {
      final resp = await http
          .get(Uri.parse('$_lokoBase/live/map'), headers: _lokoHeaders)
          .timeout(const Duration(seconds: 12));
      final json = _decodeLokoJson(resp, 'Live train map unavailable');
      if (isCancelled?.call() == true) {
        return (trains: const <LiveExtractedTrain>[], blocked: null, totalNetworkRunning: 0);
      }

      var totalNetworkRunning = 0;
      List<dynamic> rawRows = const [];
      if (json is Map<String, dynamic>) {
        final meta = json['meta'];
        if (meta is Map<String, dynamic>) {
          totalNetworkRunning = (_pickNum(meta, const ['running', 'total', 'live']) ?? 0).round();
        }
        if (json['data'] is List) rawRows = json['data'] as List<dynamic>;
      } else if (json is List) {
        rawRows = json;
      }

      final prioritySet = trainNumbers.map((e) => e.trim()).toSet();
      final parsedRows = <({
        String no,
        int dayOffset,
        double lat,
        double lng,
        int? delayMin,
        bool departed,
        bool isLive,
        String? curStn,
        String? nextStn,
      })>[];

      for (final row in rawRows) {
        if (row is List && row.length >= 6) {
          final no = row[0].toString().trim();
          final lat = row[3] is num ? (row[3] as num).toDouble() : double.tryParse(row[3].toString());
          final lng = row[4] is num ? (row[4] as num).toDouble() : double.tryParse(row[4].toString());
          if (no.isEmpty || lat == null || lng == null || lat < 5 || lat > 38 || lng < 66 || lng > 99) continue;
          final dayOff = row[2] is num ? (row[2] as num).round().clamp(0, 3) : 0;
          final delayMin = row.length > 6 && row[6] is num ? (row[6] as num).round() : null;
          final departed = row.length > 7 && (row[7] == 1 || row[7] == true);
          final isLive = row.length > 8 && (row[8] == 1 || row[8] == true);
          final curStn = row.length > 9 && row[9] is String && (row[9] as String).trim().isNotEmpty
              ? (row[9] as String).trim().toUpperCase()
              : null;
          final nextStn = row.length > 11 && row[11] is String && (row[11] as String).trim().isNotEmpty
              ? (row[11] as String).trim().toUpperCase()
              : null;
          parsedRows.add((
            no: no,
            dayOffset: dayOff,
            lat: lat,
            lng: lng,
            delayMin: delayMin,
            departed: departed,
            isLive: isLive,
            curStn: curStn,
            nextStn: nextStn,
          ));
        }
      }

      parsedRows.sort((a, b) {
        final ap = prioritySet.contains(a.no) ? 2 : (a.isLive ? 1 : 0);
        final bp = prioritySet.contains(b.no) ? 2 : (b.isLive ? 1 : 0);
        return bp.compareTo(ap);
      });

      final slice = parsedRows.take(240).toList();
      final stnCodes = <String>[];
      for (final r in slice) {
        if (r.curStn != null) stnCodes.add(r.curStn!);
        if (r.nextStn != null) stnCodes.add(r.nextStn!);
      }
      await _resolveNames(stnCodes.take(60).toList(), slice.take(60).map((e) => e.no).toList());

      final out = <LiveExtractedTrain>[];
      for (final r in slice) {
        final curName = r.curStn != null ? (_resolvedStations[r.curStn!] ?? lookupRailStation(r.curStn!)?.name ?? r.curStn!) : null;
        final nextName = r.nextStn != null ? (_resolvedStations[r.nextStn!] ?? lookupRailStation(r.nextStn!)?.name ?? r.nextStn!) : null;
        final item = LiveExtractedTrain(
          lat: r.lat,
          lon: r.lng,
          dayOffset: r.dayOffset,
          status: LokoLiveStatusParsed(
            trainNumber: r.no,
            trainName: _resolvedTrains[r.no] ?? 'Train ${r.no}',
            journeyDate: istDateIso(r.dayOffset),
            runningStatus: 'running',
            positionText: curName != null
                ? (r.departed && nextName != null ? 'Departed $curName toward $nextName' : 'Near $curName')
                : null,
            currentStationCode: r.curStn,
            currentStationName: curName,
            currentLat: r.lat,
            currentLon: r.lng,
            nextStationCode: r.nextStn,
            nextStationName: nextName,
            delayMin: r.delayMin,
            stops: const [],
            updatedAt: 'Live map',
          ),
        );
        out.add(item);
        onTrainFound?.call(item);
      }

      onProgress?.call(out.length, out.length);
      return (
        trains: out,
        blocked: null,
        totalNetworkRunning: totalNetworkRunning > 0 ? totalNetworkRunning : parsedRows.length,
      );
    } on LokoBlockedException catch (b) {
      return (trains: const <LiveExtractedTrain>[], blocked: b, totalNetworkRunning: 0);
    } catch (_) {
      return (trains: const <LiveExtractedTrain>[], blocked: null, totalNetworkRunning: 0);
    }
  }


  Future<WikimediaPhoto> fetchPhoto(String query) async {
    final key = query.trim().toLowerCase();
    if (_photoCache.containsKey(key)) return _photoCache[key]!;
    const headers = {'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)'};
    try {
      final wpUri = Uri.parse('https://en.wikipedia.org/w/api.php').replace(queryParameters: {
        'action': 'query',
        'generator': 'search',
        'gsrsearch': query,
        'gsrlimit': '4',
        'prop': 'pageimages',
        'pithumbsize': '640',
        'format': 'json',
      });
      final wpResp = await http.get(wpUri, headers: headers).timeout(const Duration(seconds: 6));
      if (wpResp.statusCode == 200) {
        final data = jsonDecode(wpResp.body) as Map<String, dynamic>;
        final pages = (data['query']?['pages'] as Map<String, dynamic>?)?.values.whereType<Map<String, dynamic>>().toList() ?? [];
        pages.sort((a, b) => ((a['index'] as num?)?.toInt() ?? 99).compareTo((b['index'] as num?)?.toInt() ?? 99));
        for (final p in pages) {
          final src = p['thumbnail']?['source'] as String?;
          if (src == null || RegExp(r'\.(svg|pdf|tif|tiff|png)(\?|$)', caseSensitive: false).hasMatch(src)) continue;
          final photo = WikimediaPhoto(url: src, credit: 'Wikimedia Commons', license: 'CC / Wiki');
          _photoCache[key] = photo;
          return photo;
        }
      }
    } catch (_) {}
    try {
      final uri = Uri.parse('https://commons.wikimedia.org/w/api.php').replace(queryParameters: {
        'action': 'query',
        'generator': 'search',
        'gsrnamespace': '6',
        'gsrsearch': query,
        'gsrlimit': '5',
        'prop': 'imageinfo',
        'iiprop': 'url|extmetadata',
        'iiurlwidth': '640',
        'format': 'json',
      });
      final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 7));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final pages = (data['query']?['pages'] as Map<String, dynamic>?)?.values ?? const [];
        for (final p in pages.whereType<Map<String, dynamic>>()) {
          final infoList = p['imageinfo'] as List<dynamic>?;
          if (infoList == null || infoList.isEmpty) continue;
          final info = infoList.first as Map<String, dynamic>;
          final src = (info['thumburl'] ?? info['url']) as String?;
          if (src == null || RegExp(r'\.(svg|pdf|tif|tiff|png)(\?|$)', caseSensitive: false).hasMatch(src)) {
            continue;
          }
          final ext = info['extmetadata'] as Map<String, dynamic>?;
          final artistRaw = ext?['Artist']?['value'] as String? ?? '';
          final credit = artistRaw.replaceAll(RegExp(r'<[^>]+>'), '').trim();
          final license = ext?['LicenseShortName']?['value'] as String?;
          final photo = WikimediaPhoto(
            url: src,
            credit: credit.isEmpty ? null : (credit.length > 50 ? credit.substring(0, 50) : credit),
            license: license,
          );
          _photoCache[key] = photo;
          return photo;
        }
      }
    } catch (_) {}
    return const WikimediaPhoto();
  }

  Future<List<OsmStation>> fetchOsmStations(String cityKey) async {
    final key = cityKey.toLowerCase();
    if (_stationCache.containsKey(key)) return _stationCache[key]!;
    final bbox = cityBbox[key];
    if (bbox == null) return const [];
    try {
      final q =
          '[out:json][timeout:15];(node["railway"="station"](${bbox[0]},${bbox[1]},${bbox[2]},${bbox[3]});node["station"="subway"](${bbox[0]},${bbox[1]},${bbox[2]},${bbox[3]}););out body 120;';
      final resp = await http
          .post(
            Uri.parse('https://overpass-api.de/api/interpreter'),
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded',
              'User-Agent': 'TimeToGo-FlightTracker/1.0 (+https://timetogo.app)',
            },
            body: 'data=${Uri.encodeQueryComponent(q)}',
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode != 200) return const [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final elements = (data['elements'] as List<dynamic>?) ?? const [];
      final out = <OsmStation>[];
      for (final el in elements.whereType<Map<String, dynamic>>()) {
        final tags = el['tags'] as Map<String, dynamic>?;
        final name = tags?['name'] as String?;
        final lat = (el['lat'] as num?)?.toDouble();
        final lon = (el['lon'] as num?)?.toDouble();
        if (name == null || lat == null || lon == null) continue;
        out.add(OsmStation(
          id: el['id'].toString(),
          name: name,
          lat: lat,
          lon: lon,
          isMetro: tags?['station'] == 'subway' || tags?['subway'] == 'yes',
        ));
      }
      _stationCache[key] = out;
      return out;
    } catch (_) {
      return const [];
    }
  }
}
