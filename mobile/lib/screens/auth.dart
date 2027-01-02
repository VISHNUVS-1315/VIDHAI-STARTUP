import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/scene.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/store.dart';
import 'forms.dart';
import 'home.dart';

/// Must be listed in Supabase -> Authentication -> URL configuration.
const redirect = 'com.valanji.app://login-callback';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.apiUrl});
  final String apiUrl;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = Supabase.instance.client.auth;
  late final _store =
      ApiStore(widget.apiUrl, () => _auth.currentSession?.accessToken);
  late final StreamSubscription<AuthState> _sub;

  @override
  void initState() {
    super.initState();
    _sub = _auth.onAuthStateChange.listen((s) {
      if (!mounted) return;
      if (s.event == AuthChangeEvent.signedOut) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
      setState(() {});
      if (s.event == AuthChangeEvent.passwordRecovery) _newPassword();
    }, onError: (Object e) {
      if (mounted) showError(context, e);
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  Future<void> _newPassword() async {
    var password = '';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: TextField(
          obscureText: true,
          decoration: InputDecoration(labelText: tr('new_password')),
          onChanged: (v) => password = v,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          FilledButton(
            onPressed: () async {
              if (password.length < 8) return;
              try {
                await _auth.updateUser(UserAttributes(password: password));
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (e) {
                if (ctx.mounted) showError(ctx, e);
              }
            },
            child: Text(tr('save')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    if (user == null) return SignIn();
    return Home(
      key: ValueKey(user.id),
      store: _store,
      onSignOut: () => _auth.signOut(scope: SignOutScope.local),
    );
  }
}

class SignIn extends StatefulWidget {
  const SignIn({super.key});

  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  final _auth = Supabase.instance.client.auth;
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _create = false;
  var _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _say(String key) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(key))));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() => _run(() async {
        final email = _email.text.trim();
        if (_create) {
          final res = await _auth.signUp(
              email: email,
              password: _password.text,
              emailRedirectTo: redirect);
          if (res.session == null && mounted) _say('check_email');
        } else {
          await _auth.signInWithPassword(
              email: email, password: _password.text);
        }
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(backgroundColor: Colors.transparent, actions: [
          TextButton(
            style: TextButton.styleFrom(backgroundColor: Colors.white),
            onPressed: () => lang.value = lang.value == 'ta' ? 'en' : 'ta',
            child: Text(lang.value == 'ta' ? 'English' : 'தமிழ்'),
          ),
        ]),
        body: Reveal(
          child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const WordmarkPill(height: 64),
              const SizedBox(height: 24),
              Glass(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
              gap(TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: tr('email')),
                validator: (v) =>
                    (v ?? '').contains('@') ? null : tr('bad_email'),
              )),
              gap(TextFormField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(labelText: tr('password')),
                validator: (v) =>
                    (v ?? '').length >= 8 ? null : tr('bad_password'),
              )),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () {
                        if (_form.currentState!.validate()) _submit();
                      },
                child: Text(tr(_create ? 'sign_up' : 'sign_in')),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _run(() => _auth.signInWithOAuth(
                        OAuthProvider.google,
                        redirectTo: redirect)),
                child: Text(tr('google')),
              ),
              FilledButton.tonal(
                onPressed: () => setState(() => _create = !_create),
                child: Text(tr(_create ? 'sign_in' : 'sign_up')),
              ),
              FilledButton.tonal(
                onPressed: _busy
                    ? null
                    : () {
                        if (!_email.text.contains('@')) {
                          _say('bad_email');
                          return;
                        }
                        _run(() async {
                          await _auth.resetPasswordForEmail(_email.text.trim(),
                              redirectTo: redirect);
                          if (mounted) _say('check_email');
                        });
                      },
                child: Text(tr('forgot')),
              ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ),
      );
}
