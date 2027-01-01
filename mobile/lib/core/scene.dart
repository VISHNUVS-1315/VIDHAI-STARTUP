import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'strings.dart';
import 'theme.dart';

/// Farmer setting: animated background and glass blur (off = battery saver).
final animate = ValueNotifier<bool>(true);

Future<void> loadAnimateSetting() async {
  animate.value =
      (await SharedPreferences.getInstance()).getBool('animate') ?? true;
}

Future<void> setAnimate(bool on) async {
  animate.value = on;
  await (await SharedPreferences.getInstance()).setBool('animate', on);
}

/// Sky, paddy field and soil with roots, drawn in code (works offline).
class Scene extends StatefulWidget {
  const Scene({super.key, required this.child});
  final Widget child;

  @override
  State<Scene> createState() => _SceneState();
}

class _SceneState extends State<Scene> with SingleTickerProviderStateMixin {
  late final _wind =
      AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void initState() {
    super.initState();
    animate.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    // also respect the phone's "remove animations" setting
    if (animate.value && !MediaQuery.of(context).disableAnimations) {
      if (!_wind.isAnimating) _wind.repeat();
    } else {
      _wind.stop();
    }
  }

  @override
  void dispose() {
    animate.removeListener(_sync);
    _wind.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
              child: CustomPaint(
                  painter: _ScenePainter(_wind, DateTime.now().hour))),
          widget.child,
        ],
      );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.wind, this.hour) : super(repaint: wind);
  final Animation<double> wind;
  final int hour;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, t = wind.value;
    final night = hour < 6 || hour >= 19;
    final dusk = !night && (hour < 8 || hour >= 17);
    final horizon = h * 0.52, ground = h * 0.80;

    // sky
    final sky = night
        ? const [Color(0xFF0E2240), Color(0xFF35557D)]
        : dusk
            ? const [Color(0xFF8FB4DA), Color(0xFFF6CE9A)]
            : const [Color(0xFF8CCBF0), Color(0xFFE4F4FC)];
    final skyRect = Rect.fromLTWH(0, 0, w, horizon);
    canvas.drawRect(
        skyRect,
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: sky)
              .createShader(skyRect));
    final sun = Offset(w * 0.78, h * 0.12);
    final light = night ? const Color(0xFFE8EEF7) : const Color(0xFFFFE7A3);
    canvas.drawCircle(
        sun,
        46,
        Paint()
          ..color = light.withAlpha(90)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24));
    canvas.drawCircle(sun, night ? 18 : 26, Paint()..color = light);

    // clouds
    final cloud = Paint()
      ..color = Colors.white.withAlpha(night ? 35 : 190)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    for (final (x, y, s) in const [
      (0.05, 0.10, 1.0),
      (0.45, 0.22, 0.7),
      (0.80, 0.30, 0.85),
    ]) {
      final cx = ((x + t) % 1.0) * (w + 200) - 100;
      for (final (dx, dy, r) in const [
        (0.0, 0.0, 24.0),
        (28.0, -10.0, 30.0),
        (58.0, 2.0, 22.0),
      ]) {
        canvas.drawCircle(Offset(cx + dx * s, h * y + dy * s), r * s, cloud);
      }
    }

    // distant hills
    canvas.drawPath(
        Path()
          ..moveTo(0, horizon)
          ..quadraticBezierTo(w * 0.22, horizon - 70, w * 0.5, horizon - 14)
          ..quadraticBezierTo(w * 0.75, horizon - 55, w, horizon - 10)
          ..lineTo(w, horizon)
          ..close(),
        Paint()..color = const Color(0xFF55796B));

    // field
    final fieldRect = Rect.fromLTRB(0, horizon, w, ground);
    canvas.drawRect(
        fieldRect,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFA8C686), Color(0xFF4F7F35)])
              .createShader(fieldRect));

    // soil
    final soilRect = Rect.fromLTRB(0, ground, w, h);
    canvas.drawRect(
        soilRect,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF79553D), Color(0xFF3C2718)])
              .createShader(soilRect));
    final random = Random(7); // same stones every frame
    final stone = Paint()..color = const Color(0x55D2B48C);
    for (var i = 0; i < 90; i++) {
      canvas.drawCircle(
          Offset(random.nextDouble() * w,
              ground + 8 + random.nextDouble() * (h - ground)),
          0.8 + random.nextDouble() * 2.2,
          stone);
    }

    // rice plants: rows get bigger towards the viewer, roots under the last row
    final blade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final root = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xAAE8D8B8);
    const rows = 4;
    for (var row = 0; row < rows; row++) {
      final depth = (row + 1) / rows;
      final y = horizon + (ground - horizon) * depth;
      final gap = 14 + 22 * depth;
      final height = 12 + 30 * depth;
      blade
        ..strokeWidth = 1 + 1.6 * depth
        ..color = Color.lerp(
            const Color(0xFF7FA95C), const Color(0xFF2F6B2A), depth)!;
      for (var x = (row.isOdd ? gap / 2 : 0.0); x < w + gap; x += gap) {
        final sway = sin(t * 2 * pi * 6 + x / 40 + row) * 4 * depth;
        for (final lean in const [-0.4, 0.0, 0.4]) {
          canvas.drawPath(
              Path()
                ..moveTo(x, y)
                ..quadraticBezierTo(x + lean * height * 0.4, y - height * 0.7,
                    x + lean * height + sway, y - height),
              blade);
        }
        if (row == rows - 1) {
          for (final spread in const [-9.0, 2.0, 10.0]) {
            canvas.drawPath(
                Path()
                  ..moveTo(x, y)
                  ..quadraticBezierTo(
                      x + spread * 0.3, y + 16, x + spread, y + 28 + spread.abs()),
                root);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.hour != hour;
}

/// Floating frosted navigation bar. Solid when effects are switched off.
class GlassNav extends StatelessWidget {
  const GlassNav({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_rounded, 'home'),
    (Icons.grass_rounded, 'my_farm'),
    (Icons.currency_rupee_rounded, 'money'),
    (Icons.person_rounded, 'profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final glass = animate.value;
    final radius = BorderRadius.circular(30);
    Widget bar = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        color: Colors.white.withAlpha(glass ? 165 : 255),
        border: Border.all(color: Colors.white, width: 1.2),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == index,
                  button: true,
                  child: InkWell(
                    borderRadius: radius,
                    onTap: () => onTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.all(6),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: i == index ? deepGreen : Colors.transparent,
                        borderRadius: radius,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_items[i].$1,
                              color: i == index ? Colors.white : deepGreen),
                          Text(
                            tr(_items[i].$2),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: i == index ? Colors.white : deepGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (glass) {
      bar = BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16), child: bar);
    }
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: ClipRRect(borderRadius: radius, child: bar),
    );
  }
}
