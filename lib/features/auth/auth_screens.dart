/// شاشات الدخول والتسجيل — حساب محلي على الجهاز.
library glowara.feature.auth;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:go_router/go_router.dart';

String? authErrorText(BuildContext context, String? code) {
  switch (code) {
    case 'invalid_email':
      return context.tr('invalidEmail');
    case 'weak_password':
      return context.tr('weakPassword');
    case 'email_exists':
      return context.tr('emailExists');
    case 'account_not_found':
      return context.tr('accountNotFound');
    case 'wrong_password':
      return context.tr('wrongPassword');
    case 'register_failed':
      return context.tr('registerFailed');
    case 'login_failed':
    default:
      return context.tr('loginFailed');
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.glowColors;
    return Scaffold(
      backgroundColor: c.scaffold,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.55),
            radius: 1.0,
            colors: <Color>[c.blush.withValues(alpha: 0.26), c.scaffold],
          ),
        ),
        child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: _FadeSlideIn(
              child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const GlowEmblem(),
                const SizedBox(height: 28),
                Text(
                  l10n.appTitle,
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Container(width: 36, height: 1.2, color: c.gold),
                    const SizedBox(width: 12),
                    Text(
                      'GLOWARA',
                      style: TextStyle(
                        fontSize: GlowType.caption,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w600,
                        color: c.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(width: 36, height: 1.2, color: c.gold),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.welcome,
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.welcomeSub,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: c.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                for (final p in const <(IconData, String)>[
                  (Icons.lock_outline, 'wlPromise1'),
                  (Icons.favorite_border, 'wlPromise2'),
                  (Icons.spa_outlined, 'wlPromise3'),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      key: Key('welcome-${p.$2}'),
                      children: <Widget>[
                        Icon(p.$1, size: 18, color: c.primary),
                        const SizedBox(width: 10),
                        Expanded(child: Text(context.tr(p.$2), style: TextStyle(color: c.onSurface, height: 1.5))),
                      ],
                    ),
                  ),
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: () => context.go('/signup'),
                    child: Text(l10n.getStarted),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton(
                    onPressed: () => context.go('/login'),
                    child: Text(l10n.login),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  context.tr('accountLocalNote'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: GlowType.caption, color: c.onSurfaceVariant, height: 1.5),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => showAboutDialog(
                    context: context,
                    applicationName: l10n.appTitle,
                    applicationVersion: '1.0.0',
                  ),
                  child: Text(l10n.about),
                ),
              ],
            ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

/// ظهور هادئ للمحتوى (تلاشٍ مع انزلاق خفيف). لا يمنع اللمس أثناء الحركة.
class _FadeSlideIn extends StatelessWidget {
  const _FadeSlideIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final state = AppState.of(context);
    final result = await state.login(email: _email.text.trim(), password: _password.text);
    if (!mounted) return;
    if (result.ok) {
      context.go('/');
    } else {
      setState(() {
        _busy = false;
        _error = authErrorText(context, result.error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.glowColors;
    return Scaffold(
      backgroundColor: c.scaffold,
      appBar: AppBar(backgroundColor: c.scaffold, elevation: 0),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.login, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(
                    l10n.welcomeSub,
                    style: TextStyle(color: c.onSurfaceVariant, height: 1.5),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: l10n.email, hintText: 'name@example.com'),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                        return context.tr('invalidEmail');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.password, hintText: context.tr('passwordHint')),
                    validator: (value) =>
                        (value ?? '').length < 6 ? context.tr('weakPassword') : null,
                    onFieldSubmitted: (_) => _busy ? null : _submit(),
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: c.danger, fontSize: GlowType.secondary)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.login),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(context.tr('noAccount'), style: TextStyle(color: c.onSurfaceVariant)),
                      TextButton(
                        onPressed: () => context.go('/signup'),
                        child: Text(l10n.signup),
                      ),
                    ],
                  ),
                  Text(
                    context.tr('accountLocalNote'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _busy = false;
  bool _adult = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_adult) {
      setState(() => _error = context.tr('ageConfirmRequired'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final state = AppState.of(context);
    final result = await state.register(
      email: _email.text.trim(),
      password: _password.text,
      name: _name.text.trim(),
    );
    if (!mounted) return;
    if (result.ok) {
      context.go('/');
    } else {
      setState(() {
        _busy = false;
        _error = authErrorText(context, result.error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.glowColors;
    return Scaffold(
      backgroundColor: c.scaffold,
      appBar: AppBar(backgroundColor: c.scaffold, elevation: 0),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.signup, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(
                    context.tr('accountLocalNote'),
                    style: TextStyle(color: c.onSurfaceVariant, height: 1.5, fontSize: GlowType.caption),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: l10n.name, hintText: context.tr('nameHint')),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: l10n.email, hintText: 'name@example.com'),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                        return context.tr('invalidEmail');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.password, hintText: context.tr('passwordHint')),
                    validator: (value) =>
                        (value ?? '').length < 6 ? context.tr('weakPassword') : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _confirm,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.confirmPassword),
                    validator: (value) =>
                        value != _password.text ? context.tr('pinMismatch') : null,
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    key: const Key('signup-age-confirm'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _adult,
                    onChanged: (v) => setState(() {
                      _adult = v ?? false;
                      if (_adult) _error = null;
                    }),
                    title: Text(context.tr('ageConfirm'), style: const TextStyle(fontSize: GlowType.secondary)),
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: c.danger, fontSize: GlowType.secondary)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.signup),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(context.tr('haveAccount'), style: TextStyle(color: c.onSurfaceVariant)),
                      TextButton(
                        onPressed: () => context.go('/login'),
                        child: Text(l10n.login),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
