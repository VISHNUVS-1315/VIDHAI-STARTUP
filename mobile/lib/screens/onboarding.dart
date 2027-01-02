import 'package:flutter/material.dart';

import '../core/scene.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/store.dart';
import 'forms.dart';

/// Language -> profile -> farm -> method -> review.
/// With [edit] set, only the profile and method are edited.
class Onboarding extends StatefulWidget {
  const Onboarding(
      {super.key, required this.store, required this.onDone, this.edit});
  final Store store;
  final VoidCallback onDone;
  final Profile? edit;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.edit?.name);
  late final _state =
      TextEditingController(text: widget.edit?.state ?? 'Tamil Nadu');
  late final _district = TextEditingController(text: widget.edit?.district);
  late final _village = TextEditingController(text: widget.edit?.village);
  late var _preference = widget.edit?.preference ?? 'unsure';
  final _farm = FarmDraft();
  late final _steps = widget.edit == null
      ? ['language', 'about_you', 'your_farm', 'method', 'review']
      : ['about_you', 'method'];
  var _step = 0;
  var _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _state, _district, _village]) {
      c.dispose();
    }
    _farm.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (!_form.currentState!.validate()) return;
    if (_step < _steps.length - 1) {
      setState(() => _step++);
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.edit == null) {
        // farm first: the profile marks onboarding as finished
        await widget.store.addFarm(_farm.build());
      }
      await widget.store.saveProfile(Profile(
        name: _name.text.trim(),
        state: _state.text.trim(),
        district: _district.text.trim(),
        village: _village.text.trim(),
        language: lang.value,
        preference: _preference,
      ));
      widget.onDone();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _body() {
    switch (_steps[_step]) {
      case 'language':
        return Column(
          children: [
            const Logo(size: 128),
            const SizedBox(height: 14),
            for (final (code, label) in [('ta', 'தமிழ்'), ('en', 'English')])
              gap(SizedBox(
                width: double.infinity,
                child: code == lang.value
                    ? FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.check),
                        label: Text(label))
                    : OutlinedButton(
                        onPressed: () => lang.value = code,
                        child: Text(label)),
              )),
          ],
        );
      case 'about_you':
        return Column(children: [
          field(_name, 'name', required: true),
          field(_state, 'state'),
          field(_district, 'district'),
          field(_village, 'village'),
        ]);
      case 'your_farm':
        return FarmFields(_farm);
      case 'method':
        return choice('method', preferences, _preference,
            (v) => _preference = v);
      default:
        final f = _farm.build();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text([
              '${tr('name')}: ${_name.text}',
              '${tr('village')}: ${_village.text}, ${_district.text}',
              '${tr('farm_name')}: ${f.name}',
              if (f.area != null) '${f.area} ${tr(f.areaUnit)}',
              '${tr('soil')}: ${tr(f.soil)}',
              '${tr('irrigation')}: ${tr(f.irrigation)}',
              '${tr('crops')}: ${f.crops.map(tr).join(', ')}',
              '${tr('method')}: ${tr(_preference)}',
            ].join('\n')),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final titleKey = _steps[_step] == 'language'
        ? 'choose_language'
        : _steps[_step];
    return PopScope(
      // system back goes to the previous step
      canPop: _step == 0,
      onPopInvoked: (didPop) {
        if (!didPop) setState(() => _step--);
      },
      child: Scaffold(
        body: SafeArea(
          child: Form(
            key: _form,
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: widget.edit == null
                          ? null
                          : IconButton.filledTonal(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                            ),
                    ),
                    const Expanded(child: WordmarkPill(height: 44)),
                    const SizedBox(width: 56),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SingleChildScrollView(
                      key: ValueKey(_step),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Reveal(
                        child: Glass(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(tr(titleKey),
                                  style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 10),
                              TweenAnimationBuilder<double>(
                                tween: Tween(
                                    end: (_step + 1) / _steps.length),
                                duration: const Duration(milliseconds: 500),
                                curve: Curves.easeOutCubic,
                                builder: (_, v, __) => LinearProgressIndicator(
                                    value: v, minHeight: 6),
                              ),
                              const SizedBox(height: 16),
                              _body(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      if (_step > 0)
                        FilledButton.tonal(
                            onPressed: _busy
                                ? null
                                : () => setState(() => _step--),
                            child: Text(tr('back'))),
                      const Spacer(),
                      FilledButton(
                        onPressed: _busy ? null : _next,
                        child: Text(tr(
                            _step == _steps.length - 1 ? 'save' : 'next')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
