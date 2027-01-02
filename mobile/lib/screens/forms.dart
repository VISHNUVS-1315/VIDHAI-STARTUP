import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'location.dart';

Widget gap(Widget child) =>
    Padding(padding: const EdgeInsets.only(bottom: 14), child: child);

Widget field(TextEditingController c, String key, {bool required = false}) =>
    gap(TextFormField(
      controller: c,
      maxLength: 80,
      decoration: InputDecoration(labelText: tr(key), counterText: ''),
      validator: required
          ? (v) => (v ?? '').trim().isEmpty ? tr('required') : null
          : null,
    ));

Widget choice(String labelKey, List<String> options, String value,
        ValueChanged<String> onChanged) =>
    gap(DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: tr(labelKey)),
      items: [
        for (final o in options)
          DropdownMenuItem(value: o, child: Text(tr(o))),
      ],
      onChanged: (v) => onChanged(v!),
    ));

/// Holds the farm form values. Used by onboarding and the farm editor.
class FarmDraft {
  FarmDraft([Farm? f])
      : id = f?.id ?? newId(),
        name = TextEditingController(text: f?.name),
        area = TextEditingController(text: f?.area?.toString()),
        location = TextEditingController(text: f?.location),
        unit = f?.areaUnit ?? 'acre',
        soil = f?.soil ?? 'unknown',
        irrigation = f?.irrigation ?? 'unknown',
        crops = {...?f?.crops};

  final String id;
  final TextEditingController name, area, location;
  String unit, soil, irrigation;
  /// Crops are added on the farm's own page; editing keeps them.
  final Set<String> crops;

  /// Kept on this phone, see [FarmGeo].
  LatLng? point;
  List<LatLng> outline = [];

  Future<void> loadGeo() async {
    final geo = await FarmGeo.load(id);
    point ??= geo.point;
    if (outline.isEmpty) outline = geo.outline;
  }

  Future<void> saveGeo() =>
      FarmGeo(point: point, outline: outline).save(id);

  /// Fill the area box from the outline drawn on the map.
  void useOutline(List<LatLng> points) {
    outline = points;
    point = points.first;
    final value = polygonArea(points) / squareMetres[unit]!;
    area.text = value.toStringAsFixed(unit == 'cent' ? 1 : 3);
  }

  Farm build() => Farm(
        id: id,
        name: name.text.trim(),
        area: double.tryParse(area.text.trim()),
        areaUnit: unit,
        location: location.text.trim(),
        soil: soil,
        irrigation: irrigation,
        crops: crops.toList(),
      );

  void dispose() {
    name.dispose();
    area.dispose();
    location.dispose();
  }
}

class FarmFields extends StatefulWidget {
  const FarmFields(this.draft, {super.key});
  final FarmDraft draft;

  @override
  State<FarmFields> createState() => _FarmFieldsState();
}

class _FarmFieldsState extends State<FarmFields> {
  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field(d.name, 'farm_name', required: true),
        gap(TextFormField(
          controller: d.area,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: tr('area')),
          validator: (v) {
            final s = (v ?? '').trim();
            if (s.isEmpty) return null;
            // up to 3 decimals, same limit as the server
            final ok = RegExp(r'^\d{1,6}(\.\d{1,3})?$').hasMatch(s);
            final n = double.tryParse(s);
            return ok && n! > 0 && n <= 100000 ? null : tr('bad_area');
          },
        )),
        choice('unit', units, d.unit, (v) => d.unit = v),
        gap(LocationField(
            controller: d.location, onPoint: (p) => d.point = p)),
        gap(OutlinedButton.icon(
          icon: const Icon(Icons.satellite_alt_rounded),
          label: Text(tr('measure_map')),
          onPressed: () async {
            final outline = await Navigator.push<List<LatLng>>(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      MeasurePage(start: d.point, outline: d.outline)),
            );
            if (outline != null && mounted) {
              setState(() => d.useOutline(outline));
            }
          },
        )),
        choice('soil', soils, d.soil, (v) => d.soil = v),
        choice('irrigation', irrigations, d.irrigation,
            (v) => d.irrigation = v),
      ],
    );
  }
}

class FarmEditor extends StatefulWidget {
  const FarmEditor({super.key, required this.store, this.farm});
  final Store store;
  final Farm? farm;

  @override
  State<FarmEditor> createState() => _FarmEditorState();
}

class _FarmEditorState extends State<FarmEditor> {
  final _form = GlobalKey<FormState>();
  late final _draft = FarmDraft(widget.farm);
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _draft.loadGeo();
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      widget.farm == null
          ? await widget.store.addFarm(_draft.build())
          : await widget.store.updateFarm(_draft.build());
      await _draft.saveGeo();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('your_farm'))),
        body: Form(
          key: _form,
          child: Card(
            margin: const EdgeInsets.all(12),
            color: Colors.white.withAlpha(225),
            child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FarmFields(_draft),
                FilledButton(
                    onPressed: _busy ? null : _save, child: Text(tr('save'))),
              ],
            ),
          ),
          ),
        ),
      );
}
