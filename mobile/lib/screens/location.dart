import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/scene.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/geo.dart';
import 'float_page.dart';

/// Type to get place suggestions, or tap the target for the live GPS position.
class LocationField extends StatefulWidget {
  const LocationField(
      {super.key, required this.controller, required this.onPoint});
  final TextEditingController controller;
  final ValueChanged<LatLng?> onPoint;

  @override
  State<LocationField> createState() => _LocationFieldState();
}

class _LocationFieldState extends State<LocationField> {
  Timer? _wait;
  var _hits = <Place>[];
  var _busy = false;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _typed(String text) {
    widget.onPoint(null); // the old map point no longer matches
    _wait?.cancel();
    if (text.trim().length < 3) {
      setState(() => _hits = []);
      return;
    }
    _wait = Timer(const Duration(milliseconds: 450), () async {
      try {
        final hits = await searchPlaces(text.trim());
        // ignore answers for text that has changed since
        if (mounted && widget.controller.text == text) {
          setState(() => _hits = hits);
        }
      } catch (_) {
        // offline: typing still works
      }
    });
  }

  void _use(Place p) {
    widget.controller.text =
        p.label.length > 200 ? p.label.substring(0, 200) : p.label;
    widget.onPoint(p.point);
    setState(() => _hits = []);
  }

  Future<void> _live() async {
    setState(() => _busy = true);
    try {
      final place = await currentPlace();
      if (mounted) _use(place);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: widget.controller,
            onChanged: _typed,
            decoration: InputDecoration(
              labelText: tr('location'),
              suffixIcon: _busy
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      tooltip: tr('live_location'),
                      icon: const Icon(Icons.my_location_rounded),
                      onPressed: _live,
                    ),
            ),
          ),
          for (final p in _hits)
            ListTile(
              dense: true,
              leading: const Icon(Icons.place_outlined),
              title: Text(p.label),
              onTap: () => _use(p),
            ),
        ],
      );
}

/// Tap the corners of a field on the satellite picture to get its area.
/// Pops the corner list.
class MeasurePage extends StatefulWidget {
  const MeasurePage(
      {super.key, this.start, this.outline = const [], this.pick = true});
  final LatLng? start;
  final List<LatLng> outline;

  /// False when only looking up an area: there is nothing to hand it to.
  final bool pick;

  @override
  State<MeasurePage> createState() => _MeasurePageState();
}

class _MeasurePageState extends State<MeasurePage> {
  final _map = MapController();
  late final _points = [...widget.outline];

  Future<void> _goToMe() async {
    try {
      _map.move(await currentPoint(), 18);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final area = polygonArea(_points);
    final start = _points.isNotEmpty ? _points.first : widget.start;
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: start ?? const LatLng(11.0, 78.0),
              initialZoom: start == null ? 7 : 17,
              maxZoom: 20,
              onTap: (_, p) => setState(() => _points.add(p)),
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: 'com.valanji.valanji',
                maxNativeZoom: 18,
              ),
              if (_points.length > 2)
                PolygonLayer(polygons: [
                  Polygon(
                    points: _points,
                    color: const Color(0x5534C759),
                    borderColor: Colors.white,
                    borderStrokeWidth: 3,
                  ),
                ]),
              MarkerLayer(markers: [
                for (final p in _points)
                  Marker(
                    point: p,
                    width: 18,
                    height: 18,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.fromBorderSide(
                            BorderSide(color: primaryGreen, width: 4)),
                      ),
                    ),
                  ),
              ]),
              const SimpleAttributionWidget(
                  source: Text('Imagery © Esri, Maxar, Earthstar')),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(children: [
                    CrystalButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: tr('back'),
                        onPressed: () => Navigator.pop(context)),
                    const Spacer(),
                    CrystalButton(
                        icon: Icons.my_location_rounded,
                        tooltip: tr('live_location'),
                        onPressed: _goToMe),
                  ]),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Glass(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _points.length < 3
                                ? tr('tap_corners')
                                : '${(area / squareMetres['acre']!).toStringAsFixed(2)} ${tr('acre')}  ·  ${(area / squareMetres['cent']!).toStringAsFixed(1)} ${tr('cent')}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Row(children: [
                            TextButton(
                              onPressed: _points.isEmpty
                                  ? null
                                  : () => setState(_points.removeLast),
                              child: Text(tr('undo')),
                            ),
                            const Spacer(),
                            if (widget.pick)
                              FilledButton(
                              onPressed: _points.length < 3
                                  ? null
                                  : () => Navigator.pop(context, _points),
                              child: Text(tr('use_area')),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
