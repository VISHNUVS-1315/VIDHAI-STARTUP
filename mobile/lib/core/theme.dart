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

/// The official logo, never cropped or stretched.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 220});
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.12),
        child: Image.asset('assets/logo.png',
            width: size,
            height: size,
            fit: BoxFit.contain,
            semanticLabel: 'VALANJI'),
      );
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
