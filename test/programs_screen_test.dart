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
import 'package:glowara/features/programs/programs_screen.dart';
import 'package:glowara/core/models/program_models.dart';
import 'package:glowara/core/repositories/program_repository.dart';
import 'package:go_router/go_router.dart';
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





final DateTime _d1 = DateTime(2026, 12, 15);
final DateTime _d2 = DateTime(2026, 12, 16);

GoRouter _router(DateTime now) => GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (context, state) => const ProgramsScreen()),
        GoRoute(path: '/programs/:id', builder: (context, state) => ProgramScreen(programId: state.pathParameters['id']!, now: now)),
      ],
    );

Future<void> _pumpApp(WidgetTester tester, AppState state, Widget? home, {DateTime? now, Size size = const Size(400, 9000), double scale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final delegates = const <LocalizationsDelegate<dynamic>>[
    AppLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];
  final theme = AppThemes.material('serene', Brightness.light, locale: state.locale, webFonts: false);
  await tester.pumpWidget(
    AppStateProvider(
      state: state,
      child: home != null
          ? MaterialApp(locale: Locale(state.locale), localizationsDelegates: delegates, supportedLocales: AppLocalizations.supportedLocales, theme: theme, home: home)
          : MaterialApp.router(routerConfig: _router(now ?? _d1), locale: Locale(state.locale), localizationsDelegates: delegates, supportedLocales: AppLocalizations.supportedLocales, theme: theme),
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

  testWidgets('list shows the three programs, none started, nothing created', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pumpApp(tester, state, null);
    for (final p in kPrograms) {
      expect(find.byKey(Key('pg-card-${p.id}')), findsOneWidget);
      expect(find.text('لم تبدئي بعد'), findsWidgets);
    }
    expect(await tester.runAsync(() => state.db.count('programRuns')), 0);
    expect(find.byKey(const Key('pg-note')), findsOneWidget);
  });

  testWidgets('start from a card, do today\'s step, tomorrow waits; list shows progress', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pumpApp(tester, state, null);
    await _tap(tester, 'pg-card-reading');
    expect(find.byKey(const Key('pg-start')), findsOneWidget);
    await _tap(tester, 'pg-start');
    expect(find.text('الخطوة 1 من 14'), findsWidgets);
    expect(find.byKey(const Key('pg-step-text')), findsOneWidget);
    await _tap(tester, 'pg-done');
    expect(find.byKey(const Key('pg-wait')), findsOneWidget);
    expect(find.byKey(const Key('pg-done')), findsNothing);
    final run = (await tester.runAsync(() => ProgramRepository(state.db).get(state.userId, 'reading')))!;
    expect(run.doneDays, <int>[1]);

    await _tap(tester, 'pg-next-now');
    expect(find.text('الخطوة 3 من 14'), findsWidgets);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
    await _settle(tester);
    expect(find.text('الخطوة 3 من 14'), findsOneWidget);
  });

  testWidgets('finishing shows the closing message and can restart', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() async {
      final repo = ProgramRepository(state.db);
      await repo.start(state.userId, 'morning');
      for (var i = 0; i < 14; i++) {
        await repo.completeNext(state.userId, 'morning', today: _d1, force: true);
      }
    });
    await _pumpApp(tester, state, ProgramScreen(programId: 'morning', now: _d1));
    expect(find.byKey(const Key('pg-finished')), findsOneWidget);
    expect(find.byKey(const Key('pg-done')), findsNothing);
    await _tap(tester, 'pg-again');
    expect(find.byKey(const Key('pg-finished')), findsNothing);
    expect(find.text('الخطوة 1 من 14'), findsWidgets);
  });

  testWidgets('leaving asks first and erases only that program', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() async {
      final repo = ProgramRepository(state.db);
      await repo.start(state.userId, 'exams');
      await repo.start(state.userId, 'reading');
    });
    await _pumpApp(tester, state, ProgramScreen(programId: 'exams', now: _d1));
    await _tap(tester, 'pg-leave');
    await tester.tap(find.text('ترك البرنامج').last);
    await _settle(tester);
    expect(await tester.runAsync(() => ProgramRepository(state.db).get(state.userId, 'exams')), isNull);
    expect(await tester.runAsync(() => ProgramRepository(state.db).get(state.userId, 'reading')), isNotNull);
  });

  testWidgets('English at 320px and 1.4x text has no overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await tester.runAsync(() => ProgramRepository(state.db).start(state.userId, 'exams'));
    await _pumpApp(tester, state, ProgramScreen(programId: 'exams', now: _d2), size: const Size(320, 9000), scale: 1.4);
    expect(find.text('Exam season'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
