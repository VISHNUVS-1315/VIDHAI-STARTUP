import 'dart:math';

import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../core/theme.dart';

/// The cartoon farmer walks in from the left, says hello and walks off.
/// Shown once, the first time the farmer reaches the home page.
class Mascot extends StatefulWidget {
  const Mascot({super.key, required this.name, required this.onDone});
  final String name;
  final VoidCallback onDone;

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with SingleTickerProviderStateMixin {
  late final _time =
      AnimationController(vsync: this, duration: const Duration(seconds: 7));

  @override
  void initState() {
    super.initState();
    _time.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _time,
          builder: (_, __) {
            final t = _time.value;
            final arrive = Curves.easeOutCubic.transform((t / 0.22).clamp(0, 1));
            final leave =
                Curves.easeInCubic.transform(((t - 0.86) / 0.14).clamp(0, 1));
            final x = -230 * (1 - arrive) - 230 * leave;
            final walking = t < 0.22 || t > 0.86;
            final bob = walking ? sin(t * 2 * pi * 22).abs() * 9 : 0.0;
            return Transform.translate(
              offset: Offset(x, -bob),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Transform.rotate(
                    angle: walking ? sin(t * 2 * pi * 11) * 0.04 : 0,
                    child: Image.asset('assets/farmer.png', height: 210),
                  ),
                  AnimatedOpacity(
                    opacity: t > 0.22 && t < 0.86 ? 1 : 0,
                    duration: const Duration(milliseconds: 300),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 160),
                      margin: const EdgeInsets.only(bottom: 130),
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                          bottomRight: Radius.circular(20),
                        ),
                      ),
                      child: Text('${tr('hi_welcome')} ${widget.name}! 👋',
                          style: const TextStyle(
                              color: deepGreen, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
}
