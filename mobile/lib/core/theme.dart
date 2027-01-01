import 'package:flutter/material.dart';

import 'strings.dart';

const primaryGreen = Color(0xFF315C3B);
const deepGreen = Color(0xFF183D29);
const leafGreen = Color(0xFF739B42);
const cream = Color(0xFFF7F5EA);
const earth = Color(0xFF806044);

ThemeData valanjiTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: primaryGreen).copyWith(
    primary: primaryGreen,
    secondary: earth,
    surface: cream,
    onSurface: deepGreen,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: cream,
    appBarTheme: const AppBarTheme(
        backgroundColor: cream, foregroundColor: deepGreen),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(),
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

/// Sun over field contours.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'VALANJI',
        child: CustomPaint(size: Size(size, size), painter: _LogoPainter()),
      );
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    canvas.drawCircle(
        Offset(w * 0.5, w * 0.34), w * 0.16, Paint()..color = leafGreen);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.07;
    for (final (i, color) in [primaryGreen, deepGreen, earth].indexed) {
      final y = w * (0.58 + i * 0.15);
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.08, y + w * 0.05)
          ..quadraticBezierTo(w * 0.45, y - w * 0.14, w * 0.92, y),
        line..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
