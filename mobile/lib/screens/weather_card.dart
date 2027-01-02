import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../core/strings.dart';
import '../data/weather.dart';

class WeatherCard extends StatefulWidget {
  const WeatherCard(
      {super.key, required this.service, required this.places, this.at});
  final WeatherService service;
  final List<String> places;
  final LatLng? at;

  @override
  State<WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<WeatherCard> {
  late Future<Weather?> _future =
      widget.service.load(widget.places, at: widget.at);

  Widget _box(List<Widget> children) => Card(
        color: Colors.white.withAlpha(238),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children),
        ),
      );

  static String _n(num? v) => v == null ? '–' : '${v.round()}';

  @override
  Widget build(BuildContext context) => FutureBuilder<Weather?>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return _box([const LinearProgressIndicator()]);
          }
          if (snap.hasError) {
            return _box([
              Text(tr('err_network')),
              TextButton(
                  onPressed: () => setState(() {
                        _future =
                            widget.service.load(widget.places, at: widget.at);
                      }),
                  child: Text(tr('retry'))),
            ]);
          }
          final w = snap.data;
          if (w == null) return _box([Text(tr('no_place'))]);
          final today = dateKey(DateTime.now());
          final days = w.days.where((d) => d.date.compareTo(today) >= 0);
          final rainy = days.isNotEmpty && (days.first.rain ?? 0) >= 60;
          return _box([
            Text('${tr('weather')} · ${w.place}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (!w.stale)
              Text(
                  '${_n(w.temp)}°C · ${tr('humidity')} ${_n(w.humidity)}% · ${tr('wind')} ${_n(w.wind)} km/h',
                  style: const TextStyle(fontSize: 18)),
            if (rainy) Text(tr('rain_hint')),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final d in days)
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Column(children: [
                      Text('${d.date.substring(8)}/${d.date.substring(5, 7)}'),
                      Text('${_n(d.max)}° / ${_n(d.min)}°'),
                      Text('💧${_n(d.rain)}%',
                          semanticsLabel: '${tr('rain')} ${_n(d.rain)}%'),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            Text(
                '${tr(w.stale ? 'saved_copy' : 'updated')} ${w.fetched.toString().substring(0, 16)}\nOpen-Meteo.com (CC BY 4.0)',
                style: const TextStyle(fontSize: 12)),
          ]);
        },
      );
}

/// Home page: only the place and the temperature.
class WeatherSummary extends StatefulWidget {
  const WeatherSummary(
      {super.key, required this.service, required this.places, this.at});
  final WeatherService service;
  final List<String> places;
  final LatLng? at;

  @override
  State<WeatherSummary> createState() => _WeatherSummaryState();
}

class _WeatherSummaryState extends State<WeatherSummary> {
  late final Future<Weather?> _future =
      widget.service.load(widget.places, at: widget.at);

  @override
  Widget build(BuildContext context) => FutureBuilder<Weather?>(
        future: _future,
        builder: (_, snap) {
          final w = snap.data;
          final typed = widget.places.firstWhere((p) => p.trim().isNotEmpty,
              orElse: () => tr('location'));
          final place = w == null || w.place.isEmpty ? typed : w.place;
          final temp = w == null || w.stale || w.temp == null
              ? '–°'
              : '${w.temp!.round()}°';
          return Row(children: [
            const Icon(Icons.place_rounded, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(place.split(',').first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w700)),
            ),
            Text(temp,
                style:
                    const TextStyle(fontSize: 40, fontWeight: FontWeight.w800)),
          ]);
        },
      );
}

String dateKey(DateTime d) => d.toIso8601String().substring(0, 10);
