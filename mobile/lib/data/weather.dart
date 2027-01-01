// Open-Meteo: CC BY 4.0 data. The free API is for NON-COMMERCIAL use only.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Day {
  const Day(this.date, this.max, this.min, this.rain);
  final String date;
  final double? max, min;
  final int? rain; // probability, %
}

class Weather {
  const Weather({
    required this.place,
    required this.temp,
    required this.humidity,
    required this.wind,
    required this.days,
    required this.fetched,
    this.stale = false,
  });

  final String place;
  final double? temp, wind;
  final int? humidity;
  final List<Day> days;
  final DateTime fetched;

  /// True when the network failed and this is a saved copy.
  final bool stale;

  static Weather parse(Map<String, dynamic> j, {bool stale = false}) {
    final c = j['current'] as Map<String, dynamic>;
    final d = j['daily'] as Map<String, dynamic>;
    final dates = (d['time'] as List).cast<String>();
    num? at(String key, int i) => (d[key] as List)[i] as num?;
    return Weather(
      place: j['place'] as String,
      fetched: DateTime.parse(j['fetched'] as String),
      temp: (c['temperature_2m'] as num?)?.toDouble(),
      humidity: (c['relative_humidity_2m'] as num?)?.round(),
      wind: (c['wind_speed_10m'] as num?)?.toDouble(),
      stale: stale,
      days: [
        for (var i = 0; i < dates.length; i++)
          Day(
            dates[i],
            at('temperature_2m_max', i)?.toDouble(),
            at('temperature_2m_min', i)?.toDouble(),
            at('precipitation_probability_max', i)?.round(),
          ),
      ],
    );
  }
}

class WeatherService {
  WeatherService({http.Client? client}) : _http = client ?? http.Client();
  final http.Client _http;

  Future<Map<String, dynamic>> _get(Uri url) async {
    final res = await _http.get(url).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// Tries each place name in order. Null when none is found.
  Future<Weather?> load(List<String> places) async {
    final names = places.map((p) => p.trim()).where((p) => p.isNotEmpty);
    if (names.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final key = 'weather_${names.join('|')}';
    try {
      for (final name in names) {
        final geo = await _get(Uri.https(
            'geocoding-api.open-meteo.com',
            '/v1/search',
            {'name': name, 'count': '1', 'countryCode': 'IN'}));
        final hits = geo['results'] as List?;
        if (hits == null || hits.isEmpty) continue;
        final hit = hits.first as Map<String, dynamic>;
        final data = await _get(Uri.https('api.open-meteo.com', '/v1/forecast', {
          'latitude': '${hit['latitude']}',
          'longitude': '${hit['longitude']}',
          'current': 'temperature_2m,relative_humidity_2m,wind_speed_10m',
          'daily':
              'temperature_2m_max,temperature_2m_min,precipitation_probability_max',
          'timezone': 'auto',
        }));
        data['place'] = [hit['name'], hit['admin2'], hit['admin1']]
            .whereType<String>()
            .join(', ');
        data['fetched'] = DateTime.now().toIso8601String();
        await prefs.setString(key, jsonEncode(data));
        return Weather.parse(data);
      }
      return null;
    } catch (_) {
      final saved = prefs.getString(key);
      if (saved == null) rethrow;
      return Weather.parse(jsonDecode(saved) as Map<String, dynamic>,
          stale: true);
    }
  }
}
