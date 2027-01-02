import 'package:flutter/material.dart';

import '../core/scene.dart';
import '../core/strings.dart';

/// A full page floating over the field video: round back button, title as
/// plain text, no bar.
class FloatPage extends StatelessWidget {
  const FloatPage(
      {super.key, required this.title, required this.children, this.actions = const []});
  final String title;
  final List<Widget> children, actions;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: Row(
                  children: [
                    CrystalButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: tr('back'),
                      onPressed: () => Navigator.maybePop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: FloatTitle(title)),
                    ...actions,
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                  children: [
                    for (final c in children) Reveal(child: c),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class FloatTitle extends StatelessWidget {
  const FloatTitle(this.text, {super.key, this.size = 22});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          color: Colors.white,
          fontSize: size,
          fontWeight: FontWeight.w800,
          shadows: const [Shadow(color: Color(0xB3000000), blurRadius: 8)],
        ),
      );
}

class CrystalButton extends StatelessWidget {
  const CrystalButton(
      {super.key, required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Glass(
        clear: true,
        radius: 24,
        padding: EdgeInsets.zero,
        child: IconButton(
          tooltip: tooltip,
          color: Colors.white,
          icon: Icon(icon),
          onPressed: onPressed,
        ),
      );
}

/// Milky panel for content that needs to be read comfortably.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white.withAlpha(228),
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children),
        ),
      );
}
