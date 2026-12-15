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
import 'package:glowara/core/security/privacy_service.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/features/ramadan/ramadan_screen.dart';
import 'package:glowara/core/models/fasting_models.dart';
import 'package:glowara/core/repositories/fasting_repository.dart';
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





final DateTime _outside = DateTime(2026, 12, 15);
DateTime get _ramadanDay => ramadanInfo(_outside).start.add(const Duration(days: 4));

Future<void> _pump(WidgetTester tester, AppState state, DateTime now, {Future<DateTime?> Function(DateTime)? pick, Size size = const Size(400, 9000), double scale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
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
        home: RamadanScreen(now: now, debugPickDate: pick),
      ),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await _settle(tester);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  testWidgets('outside Ramadan: shows days until, no today card, nothing created', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, _outside);
    final until = ramadanInfo(_outside).daysUntil;
    expect(find.text('يبدأ رمضان بعد نحو $until يومًا'), findsOneWidget);
    expect(find.byKey(const Key('rq-fasted')), findsNothing);
    expect(find.text('لا أيام قضاء مسجّلة.'), findsOneWidget);
    expect(await tester.runAsync(() => state.db.count('fastDays')), 0);
    expect(find.byKey(const Key('rq-note')), findsOneWidget);
  });

  testWidgets('khatma planner changes with the chosen days', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, _outside);
    expect(find.text('نحو 21 صفحة في اليوم'), findsOneWidget);
    await _tap(tester, 'rq-kh-10');
    expect(find.text('نحو 61 صفحة في اليوم'), findsOneWidget);
  });

  testWidgets('Ramadan day: imsak/iftar, fasted, missed adds make-up, make-up day removes it', (tester) async {
    final state = (await tester.runAsync(_state))!;
    final day = _ramadanDay;
    await _pump(tester, state, day, pick: (_) async => day.subtract(const Duration(days: 40)));
    expect(find.text('اليوم 5 من رمضان'), findsOneWidget);
    expect(find.byKey(const Key('rq-imsak')), findsOneWidget);
    expect(find.byKey(const Key('rq-iftar')), findsOneWidget);

    await _tap(tester, 'rq-fasted');
    FastDay? d = await tester.runAsync<FastDay?>(() => FastingRepository(state.db).forDay(state.userId, day));
    expect(d!.kind, 'fasted');
    expect(find.text('لا أيام قضاء مسجّلة.'), findsOneWidget);

    await _tap(tester, 'rq-missed');
    d = await tester.runAsync<FastDay?>(() => FastingRepository(state.db).forDay(state.userId, day));
    expect(d!.kind, 'missed');
    expect(find.text('المتبقي للقضاء: 1 يومًا'), findsOneWidget);

    await _tap(tester, 'rq-qada-pick');
    expect(find.text('لا أيام قضاء مسجّلة.'), findsOneWidget);
    expect(find.byKey(const Key('rq-madeup')), findsOneWidget);

    await _tap(tester, 'rq-missed'); // tapping again clears
    expect(await tester.runAsync(() => FastingRepository(state.db).forDay(state.userId, day)), isNull);
  });

  testWidgets('base owed days from earlier years adjust the remaining count', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, _outside);
    await _tap(tester, 'rq-base-plus');
    await _tap(tester, 'rq-base-plus');
    expect(find.text('المتبقي للقضاء: 2 يومًا'), findsOneWidget);
    await _tap(tester, 'rq-qada-today');
    expect(find.text('المتبقي للقضاء: 1 يومًا'), findsOneWidget);
    await _tap(tester, 'rq-qada-today'); // toggles off
    expect(find.text('المتبقي للقضاء: 2 يومًا'), findsOneWidget);
    await _tap(tester, 'rq-base-minus');
    await _tap(tester, 'rq-base-minus');
    expect(tester.widget<IconButton>(find.byKey(const Key('rq-base-minus'))).onPressed, isNull);
  });

  testWidgets('English at 320px and 1.4x text has no overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await _pump(tester, state, _ramadanDay, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('Ramadan & make-up fasts'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
