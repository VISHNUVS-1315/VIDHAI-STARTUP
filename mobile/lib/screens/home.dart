import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/scene.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/quotes.dart';
import '../data/store.dart';
import '../data/weather.dart';
import 'ai_tab.dart';
import 'farm_detail.dart';
import 'float_page.dart';
import 'forms.dart';
import 'location.dart';
import 'mascot.dart';
import 'onboarding.dart';
import 'pages.dart';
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
  var _geo = const FarmGeo(); // of the first farm, for the home weather
  Object? _error;
  var _loading = true;
  var _tab = 0;
  int? _quote;
  var _greet = false;
  final _chats = <Chat>[];
  late final _weather = widget.weather ?? WeatherService();

  @override
  void initState() {
    super.initState();
    _load();
    _welcome();
  }

  /// A new quote each time the app opens; the farmer says hello only once.
  Future<void> _welcome() async {
    final quote = await nextQuote();
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _quote = quote;
        _greet = !(prefs.getBool('greeted') ?? false);
      });
    }
  }

  Future<void> _greeted() async {
    setState(() => _greet = false);
    await (await SharedPreferences.getInstance()).setBool('greeted', true);
  }

  Future<void> _load() async {
    try {
      final profile = await widget.store.profile();
      final farms = profile == null ? <Farm>[] : await widget.store.farms();
      final tasks = await allTasks(widget.store, farms);
      final geo = farms.isEmpty
          ? const FarmGeo()
          : await FarmGeo.load(farms.first.id);
      if (!mounted) return;
      if (profile != null) lang.value = profile.language;
      setState(() {
        _profile = profile;
        _farms = farms;
        _tasks = tasks;
        _geo = geo;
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

  /// Open a full page over the field, then pick up whatever it changed.
  Future<void> _push(Widget page) async {
    await Navigator.push<void>(
        context, MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  Future<void> _addFarm() => _push(FarmEditor(store: widget.store));

  Iterable<FarmTask> get _due {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _tasks.where((t) => !t.done && !t.due.isAfter(today));
  }

  void _notifications() {
    final due = _due.toList();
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

  /// Logo, name and bell float on their own: there is no bar.
  PreferredSizeWidget _topBar() => PreferredSize(
        preferredSize: const Size.fromHeight(74),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Row(
              children: [
                const Logo(size: 52),
                Expanded(
                  child: Image.asset('assets/wordmark_glow.png',
                      height: 46, semanticLabel: 'VALANJI'),
                ),
                SizedBox(
                  width: 52,
                  child: Center(
                    child: CrystalButton(
                      icon: Icons.notifications_none_rounded,
                      tooltip: tr('notifications'),
                      onPressed: _notifications,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  void _open(int tab) {
    HapticFeedback.selectionClick();
    setState(() => _tab = tab);
  }

  /// A small see-through card that opens its full page when tapped.
  Widget _tile(Widget child, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Glass(
              clear: true,
              radius: 28,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              child: child,
            ),
          ),
        ),
      );

  /// Plain lettering straight on the field: no box.
  Widget _greeting() {
    final hour = DateTime.now().hour;
    final hello = hour < 12
        ? 'morning'
        : hour < 16
            ? 'afternoon'
            : 'evening';
    const shadows = [Shadow(color: Color(0xCC000000), blurRadius: 12)];
    final quote = _quote == null ? null : quotes[_quote!];
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(hello),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                  shadows: shadows)),
          Text(_profile!.name,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 42,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  shadows: shadows)),
          Container(
            width: 46,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
                color: const Color(0xFFD9FF8A),
                borderRadius: BorderRadius.circular(2)),
          ),
          if (quote != null)
            Text('“${lang.value == 'ta' ? quote.$1 : quote.$2}”',
                style: const TextStyle(
                    color: Color(0xFFFFF4C2),
                    fontSize: 17,
                    height: 1.5,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                    shadows: shadows)),
        ],
      ),
    );
  }

  List<Widget> _homeTab() {
    final due = _due.toList();
    return [
      _greeting(),
      if (_farms.isEmpty)
        _tile(Text(tr('add_farm')), _addFarm)
      else
        _tile(
          WeatherSummary(
            key: ValueKey(
                '${_farms.first.id}-${_farms.first.location}-${_geo.point}'),
            service: _weather,
            places: _places(_farms.first),
            at: _geo.point,
          ),
          () => _push(WeatherPage(
              service: _weather,
              places: _places(_farms.first),
              at: _geo.point)),
        ),
      _tile(
        Row(children: [
          const Icon(Icons.task_alt_rounded, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('todays_task'),
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800)),
                Text(due.isEmpty
                    ? tr('no_tasks')
                    : due.length == 1
                        ? due.first.title
                        : '${due.first.title}  +${due.length - 1}'),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ]),
        () => _push(TasksPage(store: widget.store, farms: _farms)),
      ),
    ];
  }

  List<String> _places(Farm f) =>
      [f.location, _profile!.village, _profile!.district];

  Future<void> _removeFarm(Farm f) async {
    HapticFeedback.mediumImpact();
    if (await confirm(context, '${f.name}: ${tr('remove_farm')}')) {
      await _run(() async {
        await widget.store.removeFarm(f.id);
        await FarmGeo.remove(f.id);
      });
    }
  }

  /// Tap opens the farm; press and hold removes it.
  List<Widget> _farmTab() => [
        for (final f in _farms)
          Card(
            color: Colors.white.withAlpha(232),
            margin: const EdgeInsets.only(bottom: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _push(FarmDetailPage(
                  store: widget.store, farm: f, weather: _weather)),
              onLongPress: () => _removeFarm(f),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  const CircleAvatar(
                    radius: 28,
                    backgroundColor: Color(0xFFDDEFD9),
                    child: Icon(Icons.grass_rounded,
                        color: primaryGreen, size: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(f.name,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 4),
        _tile(
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.add_circle_outline_rounded),
            const SizedBox(width: 10),
            Text(tr('add_farm'),
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800)),
          ]),
          _addFarm,
        ),
      ];

  Future<void> _fertilizerShops() async {
    try {
      // opens the maps app with shops near the farmer
      final ok = await launchUrl(
        Uri.https('www.google.com', '/maps/search/',
            {'api': '1', 'query': 'fertilizer shop near me'}),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && mounted) showError(context, tr('error'));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// A crystal square in the tools grid; no [onTap] means not built yet.
  Widget _toolCard(IconData icon, String key, [VoidCallback? onTap]) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap ??
            () => ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${tr(key)}: ${tr('soon')}'))),
        child: Glass(
          clear: true,
          radius: 26,
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 34),
              const SizedBox(height: 8),
              Text(tr(key),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              if (onTap == null)
                Text(tr('soon'), style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
      );

  List<Widget> _toolsTab() => [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
          child: FloatTitle(tr('tools'), size: 28),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.25,
          padding: EdgeInsets.zero,
          children: [
            _toolCard(
                Icons.wb_sunny_rounded,
                'weather',
                () => _push(WeatherPage(
                    service: _weather,
                    places: _farms.isEmpty
                        ? [_profile!.village, _profile!.district]
                        : _places(_farms.first),
                    at: _geo.point))),
            _toolCard(Icons.task_alt_rounded, 'todays_task',
                () => _push(TasksPage(store: widget.store, farms: _farms))),
            _toolCard(Icons.currency_rupee_rounded, 'profit_loss',
                () => _push(MoneyPage(store: widget.store, farms: _farms))),
            _toolCard(Icons.satellite_alt_rounded, 'measure_land',
                () => _push(const MeasurePage(pick: false))),
            _toolCard(Icons.storefront_rounded, 'fertilizer_shops',
                _fertilizerShops),
            _toolCard(Icons.trending_up_rounded, 'market_prices'),
            _toolCard(Icons.alarm_rounded, 'reminders'),
            _toolCard(Icons.bug_report_rounded, 'farm_problems'),
            _toolCard(Icons.shopping_bag_rounded, 'orders'),
          ],
        ),
      ];

  Widget _item(IconData icon, String key, VoidCallback onTap) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: primaryGreen),
      title: Text(tr(key)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap);

  void _toggleLanguage() {
    lang.value = lang.value == 'ta' ? 'en' : 'ta';
    final p = _profile!;
    _run(() => widget.store.saveProfile(Profile(
        name: p.name,
        state: p.state,
        district: p.district,
        village: p.village,
        language: lang.value,
        preference: p.preference)));
  }

  Future<void> _export() async {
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
  }

  Future<void> _deleteEverything() async {
    final key = widget.onSignOut == null ? 'delete_data' : 'delete_account';
    if (!await confirm(context, '${tr(key)}?\n${tr('delete_warning')}')) {
      return;
    }
    try {
      await widget.store.deleteEverything();
      await FarmGeo.removeAll();
      widget.onSignOut == null ? await _load() : await widget.onSignOut!();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  List<Widget> _accountTab() {
    final p = _profile!;
    final where =
        [p.village, p.district, p.state].where((v) => v.isNotEmpty).join(', ');
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(children: [
          CircleAvatar(
            radius: 44,
            backgroundColor: Colors.white,
            child: Text(p.name.characters.first.toUpperCase(),
                style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    color: primaryGreen)),
          ),
          const SizedBox(height: 10),
          FloatTitle(p.name, size: 26),
          FloatTitle(where, size: 14),
        ]),
      ),
      Panel(children: [
        _item(Icons.person_rounded, 'edit_profile', () {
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
        _item(Icons.translate_rounded, 'language', _toggleLanguage),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.animation, color: primaryGreen),
          title: Text(tr('animation')),
          value: animate.value,
          onChanged: (v) async {
            await setAnimate(v);
            if (mounted) setState(() {});
          },
        ),
      ]),
      Panel(children: [
        _item(Icons.copy_rounded, 'export', _export),
        if (widget.onSignOut != null)
          _item(Icons.logout_rounded, 'sign_out', () async {
            try {
              await widget.onSignOut!();
            } catch (e) {
              if (mounted) showError(context, e);
            }
          }),
        _item(
            Icons.delete_forever_rounded,
            widget.onSignOut == null ? 'delete_data' : 'delete_account',
            _deleteEverything),
        if (widget.onSignOut == null) Text(tr('local_mode')),
      ]),
    ];
  }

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
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
        children: switch (_tab) {
          0 => _homeTab(),
          1 => _farmTab(),
          3 => _toolsTab(),
          _ => _accountTab(),
        },
      ),
    );
    return Stack(
      children: [
        Scaffold(
          // the chat has its own header and side bar
          appBar: _tab == 2 ? null : _topBar(),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
            switchOutCurve: const Interval(0.7, 1),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(
                  scale: Tween(begin: 0.95, end: 1.0).animate(a),
                  child: child),
            ),
            child: KeyedSubtree(
              key: ValueKey(_tab),
              child: _tab == 2
                  ? AiTab(
                      chats: _chats,
                      ask: switch (widget.store) {
                        final ApiStore api => api.ask,
                        _ => null,
                      })
                  : list,
            ),
          ),
          bottomNavigationBar: GlassNav(index: _tab, onTap: _open),
        ),
        if (_greet && _tab == 0)
          Positioned(
            left: 0,
            bottom: 70 + MediaQuery.of(context).padding.bottom,
            child: Material(
              type: MaterialType.transparency,
              child: Mascot(name: _profile!.name, onDone: _greeted),
            ),
          ),
      ],
    );
  }
}
