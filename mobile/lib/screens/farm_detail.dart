import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/crops.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../data/weather.dart';
import 'float_page.dart';
import 'forms.dart';
import 'location.dart';
import 'pages.dart';

/// Everything about one farm. Crops are managed here.
class FarmDetailPage extends StatefulWidget {
  const FarmDetailPage(
      {super.key, required this.store, required this.farm, required this.weather});
  final Store store;
  final Farm farm;
  final WeatherService weather;

  @override
  State<FarmDetailPage> createState() => _FarmDetailPageState();
}

class _FarmDetailPageState extends State<FarmDetailPage> {
  late Farm _farm = widget.farm;
  var _geo = const FarmGeo();

  @override
  void initState() {
    super.initState();
    _loadGeo();
  }

  Future<void> _loadGeo() async {
    final geo = await FarmGeo.load(_farm.id);
    if (mounted) setState(() => _geo = geo);
  }

  Future<void> _reload() async {
    final farms = await widget.store.farms();
    final found = farms.where((f) => f.id == _farm.id);
    if (mounted && found.isNotEmpty) setState(() => _farm = found.first);
    await _loadGeo();
  }

  Future<void> _setCrops(List<String> crops) async {
    final f = _farm;
    try {
      await widget.store.updateFarm(Farm(
        id: f.id,
        name: f.name,
        area: f.area,
        areaUnit: f.areaUnit,
        location: f.location,
        soil: f.soil,
        irrigation: f.irrigation,
        crops: crops,
      ));
      await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _addCrop() async {
    if (_farm.crops.length >= 20) {
      showError(context, tr('crop_limit'));
      return;
    }
    final crop = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => const CropPicker()));
    if (crop != null && !_farm.crops.contains(crop)) {
      await _setCrops([..._farm.crops, crop]);
    }
  }

  Future<void> _edit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => FarmEditor(store: widget.store, farm: _farm)),
    );
    if (saved == true) await _reload();
  }

  Widget _fact(IconData icon, String label, String value) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFDDEFD9),
          child: Icon(icon, color: primaryGreen),
        ),
        title: Text(label, style: const TextStyle(fontSize: 13)),
        subtitle: Text(value,
            style: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.w700, color: deepGreen)),
      );

  @override
  Widget build(BuildContext context) {
    final f = _farm;
    final measured = _geo.outline.length > 2;
    return FloatPage(
      title: f.name,
      actions: [
        CrystalButton(
            icon: Icons.edit_rounded, tooltip: tr('edit'), onPressed: _edit),
      ],
      children: [
        Panel(children: [
          _fact(Icons.straighten_rounded, tr('land_area'),
              f.area == null ? '—' : '${f.area} ${tr(f.areaUnit)}'),
          _fact(Icons.place_rounded, tr('location'),
              f.location.isEmpty ? '—' : f.location),
          _fact(Icons.terrain_rounded, tr('soil'), tr(f.soil)),
          _fact(Icons.water_drop_rounded, tr('irrigation'), tr(f.irrigation)),
          OutlinedButton.icon(
            icon: const Icon(Icons.satellite_alt_rounded),
            label: Text(tr(measured ? 'view_map' : 'measure_map')),
            onPressed: () async {
              final outline = await Navigator.push<List<LatLng>>(
                context,
                MaterialPageRoute(
                    builder: (_) => MeasurePage(
                        start: _geo.point, outline: _geo.outline)),
              );
              if (outline == null) return;
              await FarmGeo(point: _geo.point, outline: outline)
                  .save(_farm.id);
              await _loadGeo();
            },
          ),
        ]),
        Panel(children: [
          Text(tr('crops'),
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (f.crops.isEmpty) Text(tr('no_crops')),
          Wrap(
            spacing: 8,
            children: [
              for (final c in f.crops)
                InputChip(
                  label: Text(tr(c)),
                  onDeleted: () =>
                      _setCrops([...f.crops]..remove(c)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
              onPressed: _addCrop,
              icon: const Icon(Icons.add),
              label: Text(tr('add_crop'))),
        ]),
        Panel(children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.wb_sunny_rounded),
            title: Text(tr('weather')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => WeatherPage(
                      service: widget.weather,
                      places: [f.location],
                      at: _geo.point)),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.currency_rupee_rounded),
            title: Text(tr('profit_loss')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => MoneyPage(
                      store: widget.store, farms: [f], farmId: f.id)),
            ),
          ),
        ]),
      ],
    );
  }
}

/// Search the crop list, or add a name that is not in it. Pops the crop.
class CropPicker extends StatefulWidget {
  const CropPicker({super.key});

  @override
  State<CropPicker> createState() => _CropPickerState();
}

class _CropPickerState extends State<CropPicker> {
  var _text = '';

  @override
  Widget build(BuildContext context) {
    final hits = findCrops(_text);
    final typed = _text.trim();
    final exact = hits.any((c) => tr(c).toLowerCase() == typed.toLowerCase());
    return Scaffold(
      appBar: AppBar(title: Text(tr('add_crop'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              autofocus: true,
              maxLength: 40,
              decoration: InputDecoration(
                  hintText: tr('search_crop'),
                  counterText: '',
                  prefixIcon: const Icon(Icons.search)),
              onChanged: (v) => setState(() => _text = v),
            ),
          ),
          Expanded(
            child: Card(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              color: Colors.white.withAlpha(232),
              child: ListView.builder(
                itemCount: hits.length + (typed.isNotEmpty && !exact ? 1 : 0),
                itemBuilder: (_, i) => i < hits.length
                    ? ListTile(
                        title: Text(tr(hits[i])),
                        onTap: () => Navigator.pop(context, hits[i]),
                      )
                    : ListTile(
                        leading: const Icon(Icons.add),
                        title: Text('"$typed"'),
                        onTap: () => Navigator.pop(context, typed),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
