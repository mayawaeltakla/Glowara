import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/repositories/auth_repository.dart';
import 'package:glowara/core/repositories/care_repository.dart';
import 'package:glowara/core/repositories/cycle_repository.dart';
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
import 'package:glowara/features/cycle/cycle_screen.dart';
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





Future<void> _pump(WidgetTester tester, AppState state, {Future<DateTime?> Function(DateTime)? pick, Size size = const Size(400, 9000), double scale = 1}) async {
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
        home: CycleScreen(now: DateTime(2026, 12, 14), debugPickDate: pick),
      ),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  testWidgets('Arabic: empty state, privacy note, no guess, nothing created', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.text('دورتي'), findsWidgets);
    expect(find.byKey(const Key('cy-privacy')), findsOneWidget);
    expect(find.byKey(const Key('cy-no-estimate')), findsOneWidget);
    expect(find.byKey(const Key('cy-disclaimer')), findsOneWidget);
    expect(await tester.runAsync(() => state.db.count('cycleDays')), 0);
    expect(await tester.runAsync(() => state.db.count('pregnancy')), 0);
  });

  testWidgets('logging a period day with flow and a symptom saves; switching off removes it', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('cy-flow-light')), findsNothing);
    await _tap(tester, find.byKey(const Key('cy-period')));
    await _tap(tester, find.byKey(const Key('cy-flow-medium')));
    await _tap(tester, find.byKey(const Key('cy-sym-cramps')));
    final d = (await tester.runAsync(() => CycleRepository(state.db).forDay(state.userId, DateTime(2026, 12, 14))))!;
    expect(d.period, true);
    expect(d.flow, 'medium');
    expect(d.symptoms, <String>{'cramps'});
    expect(find.byKey(const Key('cy-cycle-day')), findsOneWidget);

    await _tap(tester, find.byKey(const Key('cy-sym-cramps')));
    await _tap(tester, find.byKey(const Key('cy-period')));
    expect(await tester.runAsync(() => state.db.count('cycleDays')), 0);
  });

  testWidgets('pregnancy mode: set date shows week and due date; remove clears', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, pick: (_) async => DateTime(2026, 9, 7));
    await _tap(tester, find.byKey(const Key('cy-preg-set')));
    expect(find.byKey(const Key('cy-preg-weeks')), findsOneWidget);
    expect(find.textContaining('14'), findsWidgets);
    expect(find.byKey(const Key('cy-preg-tri')), findsOneWidget);
    expect(find.byKey(const Key('cy-preg-due')), findsOneWidget);
    expect(await tester.runAsync(() => state.db.count('pregnancy')), 1);
    await _tap(tester, find.byKey(const Key('cy-preg-remove')));
    expect(await tester.runAsync(() => state.db.count('pregnancy')), 0);
    expect(find.byKey(const Key('cy-preg-weeks')), findsNothing);
  });

  testWidgets('a future pregnancy date shows a check-the-date message, not a number', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, pick: (_) async => DateTime(2026, 12, 14).add(const Duration(days: 5)));
    await _tap(tester, find.byKey(const Key('cy-preg-set')));
    expect(find.byKey(const Key('cy-preg-invalid')), findsOneWidget);
    expect(find.byKey(const Key('cy-preg-weeks')), findsNothing);
  });

  testWidgets('English renders; 320px at 1.4x text has no overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await _pump(tester, state, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('My cycle'), findsWidgets);
    await _tap(tester, find.byKey(const Key('cy-period')));
    expect(find.byKey(const Key('cy-flow-heavy')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
