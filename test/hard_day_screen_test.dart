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
import 'dart:io';
import 'package:glowara/features/hard_day/hard_day_screen.dart';
import 'package:glowara/core/models/app_models.dart';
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





final DateTime _now = DateTime(2026, 12, 15);

Future<void> _pump(WidgetTester tester, AppState state, {Size size = const Size(400, 9000), double scale = 1}) async {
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
        home: HardDayScreen(now: _now),
      ),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

Future<void> _seed(AppState state) async {
  final repo = TaskRepository(state.db);
  final due = DateTime(2026, 12, 15, 9);
  for (final (id, title, priority) in <(String, String, int)>[('t1', 'مهمة منخفضة', 1), ('t2', 'مهمة عالية', 3), ('t3', 'مهمة متوسطة', 2), ('t4', 'مهمة منخفضة ثانية', 1)]) {
    await repo.save(TaskItem(id: id, userId: state.userId, title: title, dueDateTime: due, priority: priority, createdAt: due));
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  testWidgets('empty day: a kind message, no tasks note, nothing stored', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('hd-message')), findsOneWidget);
    expect(find.byKey(const Key('hd-no-tasks')), findsOneWidget);
    expect(find.byKey(const Key('hd-note')), findsOneWidget);
    expect(await tester.runAsync(() => state.db.count('tasks')), 0);
  });

  testWidgets('shows only the three most important open tasks and lets you tick one', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => _seed(state));
    await _pump(tester, state);
    expect(find.byKey(const Key('hd-task-t2')), findsOneWidget);
    expect(find.byKey(const Key('hd-task-t3')), findsOneWidget);
    expect(find.byKey(const Key('hd-task-t1')), findsOneWidget);
    expect(find.byKey(const Key('hd-task-t4')), findsNothing);
    await tester.tap(find.byKey(const Key('hd-check-t2')));
    await _settle(tester);
    final t = (await tester.runAsync(() => TaskRepository(state.db).byId('t2')))!;
    expect(t.isDoneOn(_now), true);
    // المهمة المنجزة تبقى ظاهرة (مشطوبة) ولا تحلّ محلها مهمة أخرى.
    expect(find.byKey(const Key('hd-task-t2')), findsOneWidget);
    expect(find.byKey(const Key('hd-task-t4')), findsNothing);
    expect(find.byType(Checkbox), findsNWidgets(3 + kHardDaySteps.length));
  });

  testWidgets('care steps are in-memory ticks only', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    await tester.tap(find.byKey(const Key('hd-step-water')));
    await tester.pump();
    expect(tester.widget<Checkbox>(find.byKey(const Key('hd-step-water'))).value, true);
  });

  testWidgets('breathing guide runs inhale then exhale and can stop', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('hd-breath-idle')), findsOneWidget);
    await tester.tap(find.byKey(const Key('hd-breath-start')));
    await tester.pump();
    expect(find.textContaining('شهيق'), findsOneWidget);
    await tester.pump(const Duration(seconds: kBreathInhale));
    expect(find.textContaining('زفير'), findsOneWidget);
    await tester.tap(find.byKey(const Key('hd-breath-stop')));
    await tester.pump();
    expect(find.byKey(const Key('hd-breath-idle')), findsOneWidget);
  });

  testWidgets('English at 320px and 1.4x text has no overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await tester.runAsync(() => _seed(state));
    await _pump(tester, state, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('A hard day'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('the screen stores nothing of its own', () {
    final t = File('lib/features/hard_day/hard_day_screen.dart').readAsStringSync();
    for (final bad in <String>['.put(', 'setSetting', 'settings.set', 'SharedPreferences', 'package:http', 'share_plus', 'streak', 'score']) {
      expect(t.contains(bad), false, reason: bad);
    }
  });
}
