import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/scene.dart';
import 'core/strings.dart';
import 'core/theme.dart';
import 'data/store.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'screens/splash.dart';

const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
const _apiUrl = String.fromEnvironment('API_URL');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadAnimateSetting();
  final cloud =
      _supabaseUrl.isNotEmpty && _anonKey.isNotEmpty && _apiUrl.isNotEmpty;
  if (cloud) {
    await Supabase.initialize(url: _supabaseUrl, anonKey: _anonKey);
  }
  runApp(ValanjiApp(
      home: () => SplashGate(
          child: cloud
              // not const: it has to rebuild when the language changes
              ? AuthGate(apiUrl: _apiUrl)
              : Home(store: LocalStore()))));
}

class ValanjiApp extends StatelessWidget {
  const ValanjiApp({super.key, required this.home});

  /// A builder, so that screens rebuild when the language changes.
  final Widget Function() home;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (_, code, __) => MaterialApp(
        title: 'VALANJI',
        debugShowCheckedModeBanner: false,
        theme: valanjiTheme(),
        locale: Locale(code),
        supportedLocales: const [Locale('ta'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // one video under every screen, so it never restarts on navigation
        builder: (_, child) => VideoBackground(child: child!),
        home: home(),
      ),
    );
  }
}
