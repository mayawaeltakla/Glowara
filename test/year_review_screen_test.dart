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
import 'package:glowara/features/year_review/year_review_screen.dart';
import 'package:glowara/core/models/milestone_models.dart';
import 'package:glowara/core/repositories/dream_repository.dart';
import 'package:glowara/core/repositories/library_repository.dart';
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
        home: YearReviewScreen(now: DateTime(2026, 12, 15)),
      ),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

Future<void> _seed(AppState state) async {
  await DreamRepository(state.db).save(userId: state.userId, title: 'حلم محقق 2026', stage: 'achieved', now: DateTime(2026, 5, 1));
  await DreamRepository(state.db).save(userId: state.userId, title: 'حلم قديم 2025', stage: 'achieved', now: DateTime(2025, 5, 1));
  await DreamRepository(state.db).save(userId: state.userId, title: 'حلم جارٍ', stage: 'working', now: DateTime(2026, 6, 1));
  await LibraryRepository(state.db).save(userId: state.userId, title: 'كتاب منتهٍ', status: 'finished', now: DateTime(2026, 7, 1));
  await LibraryRepository(state.db).save(userId: state.userId, title: 'كتاب يُقرأ', status: 'reading', now: DateTime(2026, 7, 2));
  final e = EarnedMilestone(id: EarnedMilestone.idFor(state.userId, 'first-task'), userId: state.userId, milestoneId: 'first-task', earnedAt: DateTime(2026, 3, 3));
  await state.db.put('milestones', e.id, e.toJson());
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  testWidgets('empty year shows a kind note, no invented numbers', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('yr-year')), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.byKey(const Key('yr-empty')), findsOneWidget);
    expect(find.byKey(const Key('yr-copy')), findsNothing);
  });

  testWidgets('shows only what happened in the selected year; year switching works', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => _seed(state));
    await _pump(tester, state);
    expect(find.textContaining('حلم محقق 2026'), findsOneWidget);
    expect(find.textContaining('حلم قديم 2025'), findsNothing);
    expect(find.textContaining('حلم جارٍ'), findsNothing);
    expect(find.textContaining('كتاب منتهٍ'), findsOneWidget);
    expect(find.textContaining('كتاب يُقرأ'), findsNothing);
    expect(find.text('• أول مهمة'), findsOneWidget);
    expect(find.byKey(const Key('yr-copy')), findsOneWidget);
    expect(tester.widget<IconButton>(find.byKey(const Key('yr-next'))).onPressed, isNull);

    await tester.tap(find.byKey(const Key('yr-prev')));
    await tester.pump();
    expect(find.text('2025'), findsOneWidget);
    expect(find.textContaining('حلم قديم 2025'), findsOneWidget);
    expect(find.textContaining('حلم محقق 2026'), findsNothing);
  });

  testWidgets('English at 320px and 1.4x text has no overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await tester.runAsync(() => _seed(state));
    await _pump(tester, state, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('Year in review'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
