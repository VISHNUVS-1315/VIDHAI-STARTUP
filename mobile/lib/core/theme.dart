import 'package:flutter/material.dart';

import 'strings.dart';

const primaryGreen = Color(0xFF2E6B3F);
const deepGreen = Color(0xFF173F2A);
const leafGreen = Color(0xFF6D9F45);
const cream = Color(0xFFF7F5EC);
const earth = Color(0xFF79553D);

ThemeData valanjiTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: primaryGreen).copyWith(
    primary: primaryGreen,
    secondary: earth,
    surface: cream,
    onSurface: deepGreen,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Jakarta',
    fontFamilyFallback: const ['Tamil'],
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SmoothTransitions(),
      TargetPlatform.iOS: SmoothTransitions(),
    }),
    colorScheme: scheme,
    // see-through, so the field video shows behind every screen
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: AppBarTheme(
        backgroundColor: Colors.white.withAlpha(215),
        foregroundColor: deepGreen,
        scrolledUnderElevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withAlpha(200),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0x552E6B3F))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(96, 52),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
    ),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 18),
      bodyMedium: TextStyle(fontSize: 16),
    ),
  );
}

/// The official logo picture in a circle, without the lettering.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 180});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset('assets/logo_circle.png',
      width: size, height: size, semanticLabel: 'VALANJI');
}

/// The old screen clears first, then the new one rises in. Both are
/// see-through, so they must not overlap.
class SmoothTransitions extends PageTransitionsBuilder {
  const SmoothTransitions();

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    final enter = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.25, 1, curve: Curves.easeOutCubic));
    final leave = Tween<double>(begin: 1, end: 0).animate(CurvedAnimation(
        parent: secondaryAnimation, curve: const Interval(0, 0.3)));
    return FadeTransition(
      opacity: leave,
      child: FadeTransition(
        opacity: enter,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.06), end: Offset.zero)
              .animate(enter),
          child: child,
        ),
      ),
    );
  }
}

void showError(BuildContext context, Object e) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(errorText(e))));
}

String errorText(Object e) {
  final s = e.toString();
  if (s.contains('SocketException') ||
      s.contains('ClientException') ||
      s.contains('TimeoutException')) {
    return tr('err_network');
  }
  if (s.contains('HTTP 401')) return tr('err_session');
  return '${tr('error')} ($s)';
}

Future<bool> confirm(BuildContext context, String message) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel'))),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('remove'))),
      ],
    ),
  );
  return ok ?? false;
}
