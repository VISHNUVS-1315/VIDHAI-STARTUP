import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/store.dart';
import '../data/weather.dart';
import 'float_page.dart';
import 'money_tab.dart';
import 'weather_card.dart';

class WeatherPage extends StatelessWidget {
  const WeatherPage(
      {super.key, required this.service, required this.places, this.at});
  final WeatherService service;
  final List<String> places;
  final LatLng? at;

  @override
  Widget build(BuildContext context) => FloatPage(
        title: tr('weather'),
        children: [WeatherCard(service: service, places: places, at: at)],
      );
}

/// Every farm's tasks. Tasks can be ticked here, not created.
class TasksPage extends StatefulWidget {
  const TasksPage({super.key, required this.store, required this.farms});
  final Store store;
  final List<Farm> farms;

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  var _tasks = <FarmTask>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final tasks = await allTasks(widget.store, widget.farms);
      if (mounted) setState(() => _tasks = tasks);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Widget _section(String key, Iterable<FarmTask> tasks) => Panel(children: [
        Text(tr(key),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        for (final t in tasks)
          CheckboxListTile(
            key: ValueKey(t.id),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: t.done,
            title: Text(t.title),
            subtitle: Text(dateOnly(t.due)),
            onChanged: (v) async {
              try {
                await widget.store.setDone(t.id, v!);
                await _load();
              } catch (e) {
                if (mounted) showError(context, e);
              }
            },
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final open = _tasks.where((t) => !t.done);
    final due = open.where((t) => !t.due.isAfter(today)).toList();
    final later = open.where((t) => t.due.isAfter(today)).toList();
    final finished = _tasks.where((t) => t.done).toList();
    return FloatPage(
      title: tr('todays_task'),
      children: [
        if (due.isEmpty)
          Panel(children: [Text(tr('no_tasks'))])
        else
          _section('today', due),
        if (later.isNotEmpty) _section('later', later),
        if (finished.isNotEmpty) _section('finished', finished),
      ],
    );
  }
}

Future<List<FarmTask>> allTasks(Store store, List<Farm> farms) async {
  final lists = await Future.wait([for (final f in farms) store.tasks(f.id)]);
  return [for (final l in lists) ...l]..sort((a, b) => a.due.compareTo(b.due));
}

class MoneyPage extends StatefulWidget {
  const MoneyPage(
      {super.key, required this.store, required this.farms, this.farmId});
  final Store store;
  final List<Farm> farms;
  final String? farmId;

  @override
  State<MoneyPage> createState() => _MoneyPageState();
}

class _MoneyPageState extends State<MoneyPage> {
  late String? _farmId = widget.farmId ??
      (widget.farms.isEmpty ? null : widget.farms.first.id);
  var _entries = <Entry>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = _farmId;
    if (id == null) return;
    try {
      final entries = await widget.store.entries(id);
      if (mounted && id == _farmId) setState(() => _entries = entries);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _edit(String kind, [Entry? entry]) async {
    final farm = widget.farms.firstWhere((f) => f.id == _farmId);
    final saved = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(
          builder: (_) => EntryForm(farm: farm, kind: kind, entry: entry)),
    );
    if (saved != null) await _run(() => widget.store.saveEntry(saved));
  }

  @override
  Widget build(BuildContext context) => FloatPage(
        title: tr('profit_loss'),
        children: widget.farms.isEmpty
            ? [Panel(children: [Text(tr('no_farm'))])]
            : [
                if (widget.farms.length > 1)
                  Panel(children: [
                    DropdownButton<String>(
                      value: _farmId,
                      isExpanded: true,
                      underline: const SizedBox(),
                      items: [
                        for (final f in widget.farms)
                          DropdownMenuItem(value: f.id, child: Text(f.name)),
                      ],
                      onChanged: (v) {
                        setState(() {
                          _farmId = v;
                          _entries = [];
                        });
                        _load();
                      },
                    ),
                  ]),
                ...moneyTab(
                  entries: _entries,
                  onAdd: _edit,
                  onEdit: (e) => _edit(e.kind, e),
                  onRemove: (e) async {
                    if (await confirm(context, tr('remove_record'))) {
                      await _run(() => widget.store.removeEntry(e.id));
                    }
                  },
                ),
              ],
      );
}
