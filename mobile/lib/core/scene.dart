import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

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

/// The paddy field video behind every screen. A still frame shows while it
/// loads, and stays when the farmer switches animation off (battery saver).
class VideoBackground extends StatefulWidget {
  const VideoBackground({super.key, required this.child});
  final Widget child;

  @override
  State<VideoBackground> createState() => _VideoBackgroundState();
}

class _VideoBackgroundState extends State<VideoBackground> {
  VideoPlayerController? _video;
  var _loading = false;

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

  bool get _wanted =>
      animate.value && !MediaQuery.of(context).disableAnimations;

  Future<void> _sync() async {
    final video = _video;
    if (video != null) {
      _wanted ? await video.play() : await video.pause();
      return;
    }
    if (!_wanted || _loading) return;
    _loading = true;
    final next = VideoPlayerController.asset(
      'assets/video/bg.mp4',
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await next.initialize();
      await next.setLooping(true);
      await next.setVolume(0);
      if (!mounted) return next.dispose();
      setState(() => _video = next);
      if (_wanted) await next.play();
    } catch (e) {
      debugPrint('Background video failed: $e'); // the still frame remains
    }
  }

  @override
  void dispose() {
    animate.removeListener(_sync);
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset('assets/bg.jpg', fit: BoxFit.cover),
        if (video != null)
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: video.value.size.width,
              height: video.value.size.height,
              child: VideoPlayer(video),
            ),
          ),
        widget.child,
      ],
    );
  }
}

/// Liquid-glass panel. [clear] is see-through crystal with white content, for
/// use over the video; otherwise it is milky, for forms. Both turn solid when
/// effects are switched off.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 30,
    this.padding = const EdgeInsets.all(8),
    this.clear = false,
  });
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool clear;

  @override
  Widget build(BuildContext context) {
    final glass = animate.value;
    final r = BorderRadius.circular(radius);
    final colors = clear
        ? glass
            ? const [Color(0x52FFFFFF), Color(0x0DFFFFFF), Color(0x24FFFFFF)]
            : const [deepGreen, deepGreen, deepGreen]
        : [
            Colors.white.withAlpha(glass ? 215 : 255),
            Colors.white.withAlpha(glass ? 135 : 255),
            Colors.white.withAlpha(glass ? 180 : 255),
          ];
    Widget content = Padding(padding: padding, child: child);
    if (clear) {
      content = IconTheme.merge(
        data: const IconThemeData(color: Colors.white),
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            color: Colors.white,
            shadows: [Shadow(color: Color(0x99000000), blurRadius: 6)],
          ),
          child: content,
        ),
      );
    }
    Widget panel = CustomPaint(
      foregroundPainter: _Rim(radius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          // a light smoke layer keeps white text readable on a bright sky
          color: clear && glass ? const Color(0x2E06200F) : null,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
              stops: const [0, 0.5, 1],
            ),
          ),
          child: Material(type: MaterialType.transparency, child: content),
        ),
      ),
    );
    if (glass) {
      panel = BackdropFilter(
          filter: ImageFilter.blur(
              sigmaX: clear ? 7 : 20, sigmaY: clear ? 7 : 20),
          child: panel);
    }
    return ClipRRect(borderRadius: r, child: panel);
  }
}

/// The glossy rim: bright where the light hits, faint along the sides.
class _Rim extends CustomPainter {
  const _Rim(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.8), Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFFFFF),
            Color(0x33FFFFFF),
            Color(0x33FFFFFF),
            Color(0xCCFFFFFF),
          ],
          stops: [0, 0.35, 0.7, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Rim old) => old.radius != radius;
}

/// The VALANJI lettering on its own glass pill.
class WordmarkPill extends StatelessWidget {
  const WordmarkPill({super.key, this.height = 52});
  final double height;

  @override
  Widget build(BuildContext context) => Center(
        child: Glass(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
          child: Image.asset('assets/wordmark.png',
              height: height, semanticLabel: 'VALANJI'),
        ),
      );
}

/// Fades and lifts its child in.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutCubic,
        child: child,
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
              offset: Offset(0, 28 * (1 - v)), child: child),
        ),
      );
}

/// Floating frosted navigation bar. Solid when effects are switched off.
class GlassNav extends StatelessWidget {
  const GlassNav({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_rounded, 'home'),
    (Icons.grass_rounded, 'farm'),
    (Icons.auto_awesome_rounded, 'ai'),
    (Icons.handyman_rounded, 'tools'),
    (Icons.person_rounded, 'account'),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Glass(
          clear: true,
          radius: 34,
          padding: const EdgeInsets.all(6),
          child: LayoutBuilder(
            builder: (_, box) {
              final width = box.maxWidth / _items.length;
              return Stack(
                children: [
                  // the liquid lens that glides between tabs
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutBack,
                    left: width * index,
                    width: width,
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.white),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xF2FFFFFF), Color(0xB3FFFFFF)],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(child: _tab(i)),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      );

  Widget _tab(int i) {
    final color = i == index ? deepGreen : Colors.white;
    return Semantics(
      selected: i == index,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: () => onTap(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: i == index ? 1.15 : 1,
                duration: const Duration(milliseconds: 300),
                child: Icon(_items[i].$1, color: color),
              ),
              Text(
                tr(_items[i].$2),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
