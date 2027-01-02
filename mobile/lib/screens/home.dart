import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/scene.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/store.dart';
import '../data/weather.dart';
import 'forms.dart';
import 'money_tab.dart';
import 'onboarding.dart';
import 'weather_card.dart';

class Home extends StatefulWidget {
  const Home(
      {super.key, required this.store, this.onSignOut, this.weather});
  final Store store;

  /// Replaced in tests.
  final WeatherService? weather;

  /// Null when running without a server.
  final Future<void> Function()? onSignOut;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Profile? _profile;
  var _farms = <Farm>[];
  var _tasks = <FarmTask>[];
  String? _farmId;
  Object? _error;
  var _loading = true;
  var _tab = 0;
  var _entries = <Entry>[];
  late final _weather = widget.weather ?? WeatherService();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await widget.store.profile();
      final farms = profile == null ? <Farm>[] : await widget.store.farms();
      final id = farms.any((f) => f.id == _farmId)
          ? _farmId
          : farms.isEmpty
              ? null
              : farms.first.id;
      final tasks = id == null ? <FarmTask>[] : await widget.store.tasks(id);
      final entries =
          id == null ? <Entry>[] : await widget.store.entries(id);
      if (!mounted) return;
      if (profile != null) lang.value = profile.language;
      setState(() {
        _profile = profile;
        _farms = farms;
        _farmId = id;
        _tasks = tasks;
        _entries = entries;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  /// Run a change, then reload. Errors are shown to the user.
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _editFarm([Farm? farm]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => FarmEditor(store: widget.store, farm: farm)),
    );
    if (saved == true) await _load();
  }

  Future<void> _addTask() async {
    final farmId = _farmId!;
    final now = DateTime.now();
    var due = DateTime(now.year, now.month, now.day);
    var title = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(tr('add_task')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                maxLength: 200,
                decoration: InputDecoration(labelText: tr('task')),
                onChanged: (v) => title = v,
              ),
              TextButton.icon(
                icon: const Icon(Icons.event),
                label: Text(dateOnly(due)),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: due,
                    firstDate: DateTime(now.year, now.month, now.day),
                    lastDate: DateTime(now.year + 2),
                  );
                  if (d != null && ctx.mounted) set(() => due = d);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('cancel'))),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('add'))),
          ],
        ),
      ),
    );
    if (ok != true || title.trim().isEmpty) return;
    await _run(() => widget.store.addTask(FarmTask(
        id: newId(), farmId: farmId, title: title.trim(), due: due)));
  }

  Farm get _farm => _farms.firstWhere((f) => f.id == _farmId);

  Future<void> _editEntry(String kind, [Entry? entry]) async {
    final saved = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(
          builder: (_) => EntryForm(farm: _farm, kind: kind, entry: entry)),
    );
    if (saved != null) await _run(() => widget.store.saveEntry(saved));
  }

  void _notifications() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due =
        _tasks.where((t) => !t.done && !t.due.isAfter(today)).toList();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Glass(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('notifications'),
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (due.isEmpty) Text(tr('no_notifications')),
                for (final t in due.take(6))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.task_alt, color: primaryGreen),
                    title: Text(t.title),
                    subtitle: Text(dateOnly(t.due)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _topBar() => PreferredSize(
        preferredSize: const Size.fromHeight(78),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
            child: Glass(
              child: Row(
                children: [
                  const Logo(size: 48),
                  Expanded(
                    child: Image.asset('assets/wordmark.png',
                        height: 40, semanticLabel: 'VALANJI'),
                  ),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton(
                      tooltip: tr('notifications'),
                      style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withAlpha(190)),
                      icon: const Icon(Icons.notifications_none_rounded,
                          color: deepGreen),
                      onPressed: _notifications,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _farmPicker() => Card(
        color: Colors.white.withAlpha(225),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButton<String>(
            value: _farmId,
            isExpanded: true,
            underline: const SizedBox(),
            items: [
              for (final f in _farms)
                DropdownMenuItem(value: f.id, child: Text(f.name)),
            ],
            onChanged: (v) {
              _farmId = v;
              _load();
            },
          ),
        ),
      );

  List<Widget> _moneyTab() => _farms.isEmpty
      ? [_panel([Text(tr('no_farm'))])]
      : [
          _farmPicker(),
          ...moneyTab(
            entries: _entries,
            onAdd: _editEntry,
            onEdit: (e) => _editEntry(e.kind, e),
            onRemove: (e) async {
              if (await confirm(context, tr('remove_record'))) {
                await _run(() => widget.store.removeEntry(e.id));
              }
            },
          ),
        ];

  Widget _panel(List<Widget> children) => Card(
        color: Colors.white.withAlpha(220),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children),
        ),
      );

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(text,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      );

  Widget _task(FarmTask t) => CheckboxListTile(
        key: ValueKey(t.id),
        controlAffinity: ListTileControlAffinity.leading,
        value: t.done,
        onChanged: (v) => _run(() => widget.store.setDone(t.id, v!)),
        title: Text(t.title),
        subtitle: Text(dateOnly(t.due)),
        secondary: IconButton(
          tooltip: tr('remove'),
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _run(() => widget.store.removeTask(t.id)),
        ),
      );

  List<Widget> _homeTab() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final hello = now.hour < 12
        ? 'morning'
        : now.hour < 16
            ? 'afternoon'
            : 'evening';
    final open = _tasks.where((t) => !t.done);
    final due = open.where((t) => !t.due.isAfter(today)).toList();
    final later = open.where((t) => t.due.isAfter(today)).toList();
    final finished = _tasks.where((t) => t.done).toList();
    return [
      _panel([
        Text('${tr(hello)}, ${_profile!.name}',
            style:
                const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
      ]),
      if (_farms.isEmpty)
        _panel([
          Text(tr('no_farm')),
          const SizedBox(height: 12),
          FilledButton(onPressed: _editFarm, child: Text(tr('add_farm'))),
        ])
      else ...[
        _farmPicker(),
        WeatherCard(
          key: ValueKey('weather-$_farmId'),
          service: _weather,
          places: [_farm.location, _profile!.village, _profile!.district],
        ),
        _panel([
          _heading(tr('today')),
          if (due.isEmpty) Text(tr('no_tasks')),
          ...due.map(_task),
          const SizedBox(height: 8),
          FilledButton.icon(
              onPressed: _addTask,
              icon: const Icon(Icons.add),
              label: Text(tr('add_task'))),
          if (later.isNotEmpty) _heading(tr('later')),
          ...later.map(_task),
          if (finished.isNotEmpty)
            ExpansionTile(
                title: Text('${tr('finished')} (${finished.length})'),
                children: finished.map(_task).toList()),
        ]),
      ],
    ];
  }

  List<Widget> _farmTab() => [
        if (_farms.isEmpty) _panel([Text(tr('no_farm'))]),
        for (final f in _farms)
          Card(
            color: Colors.white.withAlpha(225),
            child: ListTile(
              title: Text(f.name,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([
                if (f.area != null) '${f.area} ${tr(f.areaUnit)}',
                if (f.location.isNotEmpty) f.location,
                '${tr('soil')}: ${tr(f.soil)}',
                '${tr('irrigation')}: ${tr(f.irrigation)}',
                if (f.crops.isNotEmpty) f.crops.map(tr).join(', '),
              ].join('\n')),
              onTap: () => _editFarm(f),
              trailing: IconButton(
                tooltip: tr('remove'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirm(context, tr('remove_farm'))) {
                    await _run(() => widget.store.removeFarm(f.id));
                  }
                },
              ),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: _editFarm,
            icon: const Icon(Icons.add),
            label: Text(tr('add_farm'))),
      ];

  Widget _item(IconData icon, String key, VoidCallback onTap) =>
      ListTile(leading: Icon(icon), title: Text(tr(key)), onTap: onTap);

  List<Widget> _moreTab() => [
        _panel([
        _item(Icons.translate, 'language', () {
          lang.value = lang.value == 'ta' ? 'en' : 'ta';
          final p = _profile!;
          _run(() => widget.store.saveProfile(Profile(
              name: p.name,
              state: p.state,
              district: p.district,
              village: p.village,
              language: lang.value,
              preference: p.preference)));
        }),
        SwitchListTile(
          secondary: const Icon(Icons.animation),
          title: Text(tr('animation')),
          value: animate.value,
          onChanged: (v) async {
            await setAnimate(v);
            if (mounted) setState(() {});
          },
        ),
        _item(Icons.person, 'edit_profile', () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (ctx) => Onboarding(
                store: widget.store,
                edit: _profile,
                onDone: () {
                  Navigator.pop(ctx);
                  _load();
                },
              ),
            ),
          );
        }),
        _item(Icons.copy, 'export', () async {
          try {
            final data = await widget.store.export();
            await Clipboard.setData(ClipboardData(text: data));
            if (mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(tr('copied'))));
            }
          } catch (e) {
            if (mounted) showError(context, e);
          }
        }),
        if (widget.onSignOut != null)
          _item(Icons.logout, 'sign_out', () async {
            try {
              await widget.onSignOut!();
            } catch (e) {
              if (mounted) showError(context, e);
            }
          }),
        _item(
            Icons.delete_forever,
            widget.onSignOut == null ? 'delete_data' : 'delete_account',
            () async {
          final key =
              widget.onSignOut == null ? 'delete_data' : 'delete_account';
          if (!await confirm(
              context, '${tr(key)}?\n${tr('delete_warning')}')) {
            return;
          }
          try {
            await widget.store.deleteEverything();
            widget.onSignOut == null
                ? await _load()
                : await widget.onSignOut!();
          } catch (e) {
            if (mounted) showError(context, e);
          }
        }),
        if (widget.onSignOut == null)
          Padding(
              padding: const EdgeInsets.all(16),
              child: Text(tr('local_mode'))),
        ]),
      ];

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Glass(
            padding: const EdgeInsets.all(20),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(errorText(_error!), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: Text(tr('retry'))),
              if (widget.onSignOut != null)
                TextButton(
                    onPressed: widget.onSignOut, child: Text(tr('sign_out'))),
            ],
          ),
          ),
        ),
      );
    }
    if (_profile == null) {
      return Onboarding(store: widget.store, onDone: _load);
    }
    final list = RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: PageStorageKey(_tab),
        // bottom space so the floating bar never hides content
        padding: EdgeInsets.fromLTRB(
            14, 10, 14, 110 + MediaQuery.of(context).padding.bottom),
        children: switch (_tab) {
          0 => _homeTab(),
          1 => _farmTab(),
          2 => _moneyTab(),
          _ => _moreTab(),
        },
      ),
    );
    return Scaffold(
      extendBody: true,
      appBar: _topBar(),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        switchInCurve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
        switchOutCurve: const Interval(0.7, 1),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
              scale: Tween(begin: 0.95, end: 1.0).animate(a), child: child),
        ),
        child: KeyedSubtree(key: ValueKey(_tab), child: list),
      ),
      bottomNavigationBar:
          GlassNav(index: _tab, onTap: (i) => setState(() => _tab = i)),
    );
  }
}
