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
import 'package:glowara/features/challenge/challenge_screen.dart';
import 'package:glowara/core/models/challenge_models.dart';
import 'package:glowara/core/repositories/challenge_repository.dart';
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

Future<void> _pump(WidgetTester tester, AppState state, {DateTime? now, Size size = const Size(400, 9000), double scale = 1}) async {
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
        home: ChallengeScreen(key: ValueKey<DateTime?>(now), now: now ?? _now),
      ),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await _settle(tester);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  testWidgets('empty: a kind note, no invented numbers; nothing created', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('ch-empty')), findsOneWidget);
    expect(find.byKey(const Key('ch-note')), findsOneWidget);
    expect(await tester.runAsync(() => state.db.count('challenges')), 0);
  });

  testWidgets('creating requires a title, then shows day 1 and lets me tick today but not the future', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    await _tap(tester, find.byKey(const Key('ch-add')));
    await _tap(tester, find.byKey(const Key('ch-save')));
    expect(find.text('اكتبي ما تريدين تجربته.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ch-title')), 'مشي عشر دقائق');
    await _tap(tester, find.byKey(const Key('ch-len-7')));
    await _tap(tester, find.byKey(const Key('ch-save')));
    final list = (await tester.runAsync(() => ChallengeRepository(state.db).all(state.userId)))!;
    expect(list.single.days, 7);
    final id = list.single.id;
    expect(find.text('اليوم 1 من 7'), findsOneWidget);

    await _tap(tester, find.byKey(Key('ch-day-$id-1')));
    expect(find.text('أيام حضورك: 1'), findsOneWidget);
    await _tap(tester, find.byKey(Key('ch-day-$id-3'))); // المستقبل: لا يحدث شيء
    expect(find.text('أيام حضورك: 1'), findsOneWidget);
    await _tap(tester, find.byKey(Key('ch-day-$id-1'))); // إلغاء التعليم
    expect(find.text('أيام حضورك: 0'), findsOneWidget);
  });

  testWidgets('after the window the challenge shows as ended with a kind message', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => ChallengeRepository(state.db).create(userId: state.userId, title: 'قراءة', days: 7, today: _now));
    await _pump(tester, state, now: _now.add(const Duration(days: 10)));
    expect(find.text('انتهى تحدّيك'), findsOneWidget);
    expect(find.textContaining('ما بدأتِه يبقى لكِ'), findsOneWidget);
  });

  testWidgets('deleting asks first and removes only that challenge', (tester) async {
    final state = (await tester.runAsync(_state))!;
    late Challenge keep;
    late Challenge drop;
    await tester.runAsync(() async {
      final repo = ChallengeRepository(state.db);
      keep = await repo.create(userId: state.userId, title: 'أبقيه', days: 14, today: _now);
      drop = await repo.create(userId: state.userId, title: 'أحذفه', days: 14, today: _now);
    });
    await _pump(tester, state);
    await _tap(tester, find.byKey(Key('ch-del-${drop.id}')));
    await tester.tap(find.text('حذف').last);
    await _settle(tester);
    expect(await tester.runAsync(() => ChallengeRepository(state.db).byId(state.userId, drop.id)), isNull);
    expect(await tester.runAsync(() => ChallengeRepository(state.db).byId(state.userId, keep.id)), isNotNull);
  });

  testWidgets('English at 320px and 1.4x text has no overflow (30-day challenge)', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await tester.runAsync(() => ChallengeRepository(state.db).create(userId: state.userId, title: 'Read every day, even a little bit', days: 30, today: _now));
    await _pump(tester, state, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('My challenges'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
