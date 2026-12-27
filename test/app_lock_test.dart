import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/repositories/auth_repository.dart';
import 'package:glowara/core/repositories/care_repository.dart';
import 'package:glowara/core/repositories/habit_repository.dart';
import 'package:glowara/core/repositories/health_repository.dart';
import 'package:glowara/core/repositories/journal_repository.dart';
import 'package:glowara/core/repositories/language_repository.dart';
import 'package:glowara/core/repositories/progress_repository.dart';
import 'package:glowara/core/repositories/settings_repository.dart';
import 'package:glowara/core/repositories/study_repository.dart';
import 'package:glowara/core/repositories/task_repository.dart';
import 'package:glowara/core/repositories/worship_repository.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/security/privacy_service.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/app_lock_gate.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/test_db.dart';

Future<AppState> _state({String locale = 'ar'}) async {
  final db = await openTestDatabase();
  final settings = SettingsRepository(db);
  final state = AppState(
    db: db,
    auth: AuthRepository(db, iterations: 10),
    settings: settings,
    privacy: PrivacyService(db, iterations: 10),
    tasks: TaskRepository(db),
    habits: HabitRepository(db),
    worship: WorshipRepository(db),
    journal: JournalRepository(db),
    study: StudyRepository(db),
    care: CareRepository(db),
    health: HealthRepository(db),
    language: LanguageRepository(db),
    progress: ProgressRepository(db, settings),
  );
  await state.register(email: 'maya@example.com', password: 'secret1', name: 'مايا');
  await state.initialize();
  await state.setLocale(locale);
  return state;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}





DateTime _t = DateTime(2026, 12, 14, 10);

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppStateProvider(
      state: state,
      child: MaterialApp(
        locale: Locale(state.locale),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppThemes.material('serene', Brightness.light, locale: state.locale, webFonts: false),
        builder: (context, child) => AppLockGate(clock: () => _t, child: child!),
        home: const Scaffold(body: Text('secret-home', key: Key('home'))),
      ),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

Future<void> _enable(WidgetTester tester, AppState state) => tester.runAsync(() async {
      await state.setPin('1234');
      await state.setAppLock(true);
      await state.initialize();
    }) as Future<void>;

Future<void> _unlock(WidgetTester tester, String pin) async {
  await tester.enterText(find.byKey(const Key('al-pin')), pin);
  // التحقق من الـPIN صار في isolate: نضغط وننتظر داخل runAsync (وقت حقيقي،
  // لا الساعة الوهمية) كي يُنشأ الـisolate ويكتمل.
  await tester.runAsync(() async {
    await tester.tap(find.byKey(const Key('al-unlock')));
    await Future<void>.delayed(const Duration(milliseconds: 800));
  });
  await _settle(tester);
}

void _away(WidgetTester tester, Duration d) {
  final b = tester.binding;
  b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  b.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  _t = _t.add(d);
  b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  testWidgets('lock disabled: app opens normally', (tester) async {
    _t = DateTime(2026, 12, 14, 10);
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('home')), findsOneWidget);
    expect(find.byKey(const Key('al-pin')), findsNothing);
  });

  testWidgets('lock enabled: opens locked, wrong PIN refused, right PIN unlocks', (tester) async {
    _t = DateTime(2026, 12, 14, 10);
    final state = (await tester.runAsync(_state))!;
    await _enable(tester, state);
    expect(state.appLockEnabled, true);
    await _pump(tester, state);
    expect(find.byKey(const Key('al-pin')), findsOneWidget);
    expect(find.byKey(const Key('home')), findsNothing);

    await _unlock(tester, '0000');
    expect(find.byKey(const Key('al-pin')), findsOneWidget);
    expect(find.text('الرمز غير صحيح.'), findsOneWidget);

    await _unlock(tester, '1234');
    expect(find.byKey(const Key('al-pin')), findsNothing);
    expect(find.byKey(const Key('home')), findsOneWidget);
  });

  testWidgets('an internal PIN derivation error is not shown as a wrong PIN nor counted', (tester) async {
    _t = DateTime(2026, 12, 14, 10);
    final state = (await tester.runAsync(_state))!;
    await _enable(tester, state);
    await tester.runAsync(() => state.db.setSetting('pin_iterations', 0)); // اشتقاق يفشل
    await _pump(tester, state);

    await _unlock(tester, '1234');
    expect(find.byKey(const Key('al-pin')), findsOneWidget);
    expect(find.text('تعذّر التحقق من الرمز الآن. حاولي مرة أخرى.'), findsOneWidget);
    expect(find.text('الرمز غير صحيح.'), findsNothing);
    expect(await tester.runAsync(() => state.db.getSetting('pin_failed')), isNull);
    // الزر ما زال قابلًا للاستخدام (لا حالة تحميل دائمة).
    expect(tester.widget<FilledButton>(find.byKey(const Key('al-unlock'))).onPressed, isNotNull);
  });

  testWidgets('short absence does not lock; long absence does', (tester) async {
    _t = DateTime(2026, 12, 14, 10);
    final state = (await tester.runAsync(_state))!;
    await _enable(tester, state);
    await _pump(tester, state);
    await _unlock(tester, '1234');
    expect(find.byKey(const Key('home')), findsOneWidget);

    _away(tester, const Duration(seconds: 10));
    await tester.pump();
    expect(find.byKey(const Key('al-pin')), findsNothing);

    _away(tester, const Duration(seconds: 45));
    await tester.pump();
    expect(find.byKey(const Key('al-pin')), findsOneWidget);
    expect(find.byKey(const Key('home')), findsNothing);
  });

  testWidgets('cannot enable without a PIN; removing the PIN switches the lock off', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => state.setAppLock(true));
    expect(state.appLockEnabled, false);
    await tester.runAsync(() async {
      await state.setPin('1234');
      await state.setAppLock(true);
    });
    expect(state.appLockEnabled, true);
    await tester.runAsync(() => state.removePin());
    expect(state.appLockEnabled, false);
    expect(await tester.runAsync(() => state.db.getSetting('applock_enabled')), false);
  });

  test('the lock flag is device-only and not exported', () {
    expect(LocalDatabase.isExportableSetting('applock_enabled'), isFalse);
  });
}
