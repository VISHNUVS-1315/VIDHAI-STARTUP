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

  /// The tool opened full page inside the Tools tab: 'money' or 'weather'.
  String? _tool;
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
              clear: true,
              child: Row(
                children: [
                  const Logo(size: 48),
                  Expanded(
                    child: Image.asset('assets/wordmark_glow.png',
                        height: 46, semanticLabel: 'VALANJI'),
                  ),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: IconButton(
                      tooltip: tr('notifications'),
                      style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withAlpha(45),
                          side: const BorderSide(color: Colors.white70)),
                      icon: const Icon(Icons.notifications_none_rounded,
                          color: Colors.white),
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

  void _open(int tab, [String? tool]) {
    HapticFeedback.selectionClick();
    setState(() {
      _tab = tab;
      _tool = tool;
    });
  }

  /// A small see-through summary that opens its full page when tapped.
  Widget _tile(IconData icon, String title, Widget detail, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Glass(
              clear: true,
              radius: 26,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(icon, size: 30),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        detail,
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        ),
      );

  List<String> get _places =>
      [_farm.location, _profile!.village, _profile!.district];

  List<Widget> _homeTab() {
    final hour = DateTime.now().hour;
    final hello = hour < 12
        ? 'morning'
        : hour < 16
            ? 'afternoon'
            : 'evening';
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Glass(
          clear: true,
          radius: 26,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Text('${tr(hello)}, ${_profile!.name}',
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        ),
      ),
      if (_farms.isEmpty)
        _panel([
          Text(tr('no_farm')),
          const SizedBox(height: 12),
          FilledButton(onPressed: _editFarm, child: Text(tr('add_farm'))),
        ])
      else ...[
        _farmPicker(),
        const SizedBox(height: 8),
        _tile(
          Icons.wb_sunny_rounded,
          tr('weather'),
          WeatherSummary(
            key: ValueKey('summary-$_farmId'),
            service: _weather,
            places: _places,
          ),
          () => _open(3, 'weather'),
        ),
        _tile(
          Icons.grass_rounded,
          _farm.name,
          Text([
            if (_farm.area != null) '${_farm.area} ${tr(_farm.areaUnit)}',
            if (_farm.location.isNotEmpty) _farm.location,
            if (_farm.area == null && _farm.location.isEmpty) tr('farm'),
          ].join(' · ')),
          () => _open(1),
        ),
        _tile(
          Icons.currency_rupee_rounded,
          tr('money'),
          Text(rupees(Summary(_entries).net)),
          () => _open(3, 'money'),
        ),
      ],
    ];
  }

  List<Widget> _aiTab() => [
        _panel([
          const Icon(Icons.auto_awesome_rounded,
              size: 48, color: primaryGreen),
          const SizedBox(height: 10),
          Text(tr('ai_soon'), textAlign: TextAlign.center),
        ]),
      ];

  List<Widget> _toolsTab() {
    if (_tool == null) {
      return [
        _tile(Icons.currency_rupee_rounded, tr('money'), const SizedBox(),
            () => _open(3, 'money')),
        _tile(Icons.wb_sunny_rounded, tr('weather'), const SizedBox(),
            () => _open(3, 'weather')),
      ];
    }
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: IconButton.filledTonal(
          tooltip: tr('back'),
          onPressed: () => _open(3),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      const SizedBox(height: 8),
      if (_tool == 'money')
        ..._moneyTab()
      else if (_farms.isEmpty)
        _panel([Text(tr('no_farm'))])
      else ...[
        _farmPicker(),
        WeatherCard(
          key: ValueKey('weather-$_farmId'),
          service: _weather,
          places: _places,
        ),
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
        key: PageStorageKey('$_tab-$_tool'),
        // bottom space so the floating bar never hides content
        padding: EdgeInsets.fromLTRB(
            14, 10, 14, 110 + MediaQuery.of(context).padding.bottom),
        children: switch (_tab) {
          0 => _homeTab(),
          1 => _farmTab(),
          2 => _aiTab(),
          3 => _toolsTab(),
          _ => _moreTab(),
        },
      ),
    );
    return PopScope(
      // system back closes an open tool first
      canPop: _tool == null,
      onPopInvoked: (didPop) {
        if (!didPop) setState(() => _tool = null);
      },
      child: Scaffold(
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
        child: KeyedSubtree(key: ValueKey('$_tab-$_tool'), child: list),
      ),
      bottomNavigationBar:
          GlassNav(index: _tab, onTap: _open),
      ),
    );
  }
}
