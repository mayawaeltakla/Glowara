/// قفل التطبيق: عند تفعيله يغطي كل شيء بشاشة رمز عند الفتح وبعد غياب التطبيق
/// عن الواجهة أكثر من [AppLockGate.graceSeconds] ثانية.
/// حاجز واجهة فقط (لا يشفّر البيانات)، ويستعمل رمز القفل الموجود نفسه.
library glowara.widgets.app_lock_gate;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/state/app_state.dart';

class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child, this.clock});

  final Widget child;

  /// للاختبار فقط.
  final DateTime Function()? clock;

  static const int graceSeconds = 30;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  bool _locked = false;
  bool _started = false;
  DateTime? _leftAt;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppState.maybeOf(context);
    if (state == null) return;
    // يُقفل عند أول لحظة تكون فيها التهيئة منتهية والقفل مفعّلًا.
    if (!_started && !state.isLoading) {
      _started = true;
      _locked = state.appLockEnabled;
    }
    // تعطيل القفل من الإعدادات يرفعه فورًا.
    if (_locked && !state.appLockEnabled && !state.isLoading) _locked = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    final state = AppState.maybeOf(context);
    if (state == null) return;
    if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
      _leftAt ??= _now();
    } else if (s == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left != null && state.appLockEnabled && _now().difference(left).inSeconds >= AppLockGate.graceSeconds) {
        setState(() => _locked = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.maybeOf(context);
    final locked = _locked && state != null && state.appLockEnabled;
    return Stack(
      children: <Widget>[
        // يبقى التطبيق حيًّا تحت القفل ليعود المستخدم إلى مكانه، لكنه غير مرئي ولا يقبل لمسًا.
        Visibility(visible: !locked, maintainState: true, maintainAnimation: true, child: widget.child),
        if (locked)
          Positioned.fill(
            child: Overlay(
              initialEntries: <OverlayEntry>[
                OverlayEntry(builder: (_) => _LockScreen(onUnlocked: () => setState(() => _locked = false))),
              ],
            ),
          ),
      ],
    );
  }
}

class _LockScreen extends StatefulWidget {
  const _LockScreen({required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  State<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<_LockScreen> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final state = AppState.of(context);
    setState(() => _busy = true);
    final ok = await state.verifyPin(_pin.text.trim());
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
      return;
    }
    final key = await state.pinFailureMessageKey();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = context.tr(key);
      _pin.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.lock_outline, size: 48, color: theme.colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(context.tr('alTitle'), key: const Key('al-title'), style: theme.textTheme.titleLarge),
                  const SizedBox(height: 20),
                  TextField(
                    key: const Key('al-pin'),
                    controller: _pin,
                    autofocus: true,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(labelText: context.tr('alEnter'), errorText: _error),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(key: const Key('al-unlock'), onPressed: _busy ? null : _submit, child: Text(context.tr('alUnlock'))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
