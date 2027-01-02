// Place search: Photon (OpenStreetMap data). Satellite tiles: see location.dart.
import 'dart:convert';
import 'dart:math';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Area of a field outline in square metres (flat-earth is fine at farm size).
double polygonArea(List<LatLng> points) {
  if (points.length < 3) return 0;
  const radius = 6378137.0;
  final lat0 = points.first.latitude * pi / 180;
  final xy = [
    for (final p in points)
      (
        (p.longitude - points.first.longitude) * pi / 180 * radius * cos(lat0),
        (p.latitude - points.first.latitude) * pi / 180 * radius,
      )
  ];
  var sum = 0.0;
  for (var i = 0; i < xy.length; i++) {
    final a = xy[i], b = xy[(i + 1) % xy.length];
    sum += a.$1 * b.$2 - b.$1 * a.$2;
  }
  return sum.abs() / 2;
}

const squareMetres = {'acre': 4046.8564224, 'hectare': 10000.0, 'cent': 40.468564224};

class Place {
  const Place(this.label, this.point);
  final String label;
  final LatLng point;

  static Place parse(Map<String, dynamic> feature) {
    final p = feature['properties'] as Map<String, dynamic>;
    final c = (feature['geometry'] as Map)['coordinates'] as List;
    final parts = <String>{
      for (final k in ['name', 'city', 'county', 'state', 'country'])
        if (p[k] is String) p[k] as String,
    };
    return Place(parts.join(', '),
        LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()));
  }
}

Future<List<Place>> _photon(Uri url) async {
  final res = await http.get(url, headers: {'User-Agent': 'Valanji/0.1'}).timeout(
      const Duration(seconds: 10));
  if (res.statusCode != 200) return const [];
  final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  return [for (final f in j['features'] as List) Place.parse(f)];
}

/// Search as you type, favouring places near Tamil Nadu.
Future<List<Place>> searchPlaces(String text) => _photon(Uri.https(
    'photon.komoot.io', '/api/', {'q': text, 'limit': '6', 'lat': '11', 'lon': '78'}));

/// The phone's GPS position. Throws a readable message when it cannot.
Future<LatLng> currentPoint() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw Exception('Turn on location (GPS)');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    throw Exception('Location permission was not given');
  }
  final p = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
  );
  return LatLng(p.latitude, p.longitude);
}

Future<Place> currentPlace() async {
  final point = await currentPoint();
  try {
    final hits = await _photon(Uri.https('photon.komoot.io', '/reverse',
        {'lat': '${point.latitude}', 'lon': '${point.longitude}'}));
    if (hits.isNotEmpty) return Place(hits.first.label, point);
  } catch (_) {
    // offline: the coordinates are still useful
  }
  return Place(
      '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
      point);
}

/// A farm's map point and outline. Kept on this phone: the server has no
/// field for them yet.
class FarmGeo {
  const FarmGeo({this.point, this.outline = const []});
  final LatLng? point;
  final List<LatLng> outline;

  static String _key(String farmId) => 'geo_$farmId';

  static List<double> _pair(LatLng p) => [p.latitude, p.longitude];
  static LatLng _latLng(dynamic v) =>
      LatLng((v[0] as num).toDouble(), (v[1] as num).toDouble());

  static Future<FarmGeo> load(String farmId) async {
    final raw = (await SharedPreferences.getInstance()).getString(_key(farmId));
    if (raw == null) return const FarmGeo();
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return FarmGeo(
      point: j['point'] == null ? null : _latLng(j['point']),
      outline: [for (final p in j['outline'] as List) _latLng(p)],
    );
  }

  Future<void> save(String farmId) async {
    await (await SharedPreferences.getInstance()).setString(
        _key(farmId),
        jsonEncode({
          'point': point == null ? null : _pair(point!),
          'outline': [for (final p in outline) _pair(p)],
        }));
  }

  static Future<void> remove(String farmId) async {
    await (await SharedPreferences.getInstance()).remove(_key(farmId));
  }

  static Future<void> removeAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().where((k) => k.startsWith('geo_')).toList()) {
      await prefs.remove(k);
    }
  }
}
