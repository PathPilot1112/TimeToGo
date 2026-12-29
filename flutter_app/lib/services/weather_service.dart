import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class WeatherService {
  static final Map<String, WeatherCurrent> _cache = {};

  Future<WeatherCurrent?> fetchCurrent(double lat, double lon) async {
    final key = '${lat.toStringAsFixed(2)},${lon.toStringAsFixed(2)}';
    if (_cache.containsKey(key)) return _cache[key];

    try {
      final uri = Uri.parse('https://api.open-meteo.com/v1/forecast').replace(
        queryParameters: {
          'latitude': lat.toStringAsFixed(3),
          'longitude': lon.toStringAsFixed(3),
          'current': 'temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m,wind_direction_10m',
          'wind_speed_unit': 'kn',
        },
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return null;
      final parsed = WeatherCurrent.fromOpenMeteo(jsonDecode(resp.body) as Map<String, dynamic>);
      _cache[key] = parsed;
      return parsed;
    } catch (_) {
      return null;
    }
  }
}
