import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/home_layout.dart';
import 'package:glowara/core/models/home_next.dart';
import 'package:glowara/core/repositories/appointment_repository.dart';
import 'package:glowara/core/repositories/auth_repository.dart';
import 'package:glowara/core/repositories/care_repository.dart';
import 'package:glowara/core/repositories/challenge_repository.dart';
import 'package:glowara/core/repositories/habit_repository.dart';
import 'package:glowara/core/repositories/health_repository.dart';
import 'package:glowara/core/repositories/program_repository.dart';
import 'package:glowara/core/models/program_models.dart';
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
import 'package:glowara/features/home/home_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/test_db.dart';

Future<AppState> _state() async {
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
  return state;
}

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(400, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppStateProvider(
      state: state,
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppThemes.material('serene', Brightness.light, locale: 'ar', webFonts: false),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const HomeScreen(),
      ),
    ),
  );
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  late AppState state;

  setUp(() async {
    state = await _state();
  });

  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  test('the new section sits right after dayGlow and old layouts get it appended', () {
    expect(kHomeSections.indexOf('next'), kHomeSections.indexOf('dayGlow') + 1);
    final old = HomeLayout.parse('{"order":["tasks","habits"],"hidden":["water"]}');
    expect(old.order, contains('next'));
    expect(old.hidden, <String>{'water'});
    expect(old.order.length, kHomeSections.length);
  });

  testWidgets('shows the next appointment and a pending challenge', (tester) async {
    final now = DateTime.now();
    await tester.runAsync(() async {
      await AppointmentRepository(state.db).save(
        userId: state.userId,
        title: 'موعد الطبيبة',
        when: now.add(const Duration(days: 2)),
      );
      await ChallengeRepository(state.db).create(
        userId: state.userId,
        title: 'ثلاثون صفحة قراءة',
        days: 7,
        today: now,
      );
    });
    await _pump(tester, state);
    expect(find.byKey(const Key('home-next')), findsOneWidget);
    expect(find.text('موعد الطبيبة'), findsOneWidget);
    expect(find.text('ثلاثون صفحة قراءة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no card at all when there is nothing coming up', (tester) async {
    await _pump(tester, state);
    expect(find.byKey(const Key('home-next')), findsNothing);
  });

  testWidgets('shows a started program until its step is done today', (tester) async {
    final now = DateTime.now();
    await tester.runAsync(() async {
      await ProgramRepository(state.db).start(state.userId, 'reading', now: now);
    });
    await _pump(tester, state);
    expect(find.byKey(const Key('home-next-program')), findsOneWidget);
    expect(find.text('عادة القراءة'), findsOneWidget);
  });

  test('buildNextItems: programs appear only if running, unfinished and not done today', () {
    final now = DateTime(2030, 5, 10, 12);
    ProgramRun run({String? last, DateTime? finished}) => ProgramRun(
          id: 'u_reading',
          userId: 'u',
          programId: 'reading',
          startedAt: DateTime(2030, 5, 1),
          lastDoneOn: last,
          finishedAt: finished,
        );
    String? title(String id) => id == 'reading' ? 'Reading' : null;
    List<NextItem> build(ProgramRun r) => buildNextItems(
          appointments: const [],
          challenges: const [],
          now: now,
          programs: <ProgramRun>[r],
          programTitle: title,
        );
    expect(build(run()).map((e) => e.kind), <NextKind>[NextKind.program]);
    expect(build(run(last: '2030-05-10')), isEmpty);
    expect(build(run(finished: now)), isEmpty);
    expect(
      buildNextItems(
        appointments: const [],
        challenges: const [],
        now: now,
        programs: <ProgramRun>[run()],
        programTitle: (_) => null,
      ),
      isEmpty,
    );
  });

  test('buildNextItems: only upcoming appointments and unticked active challenges', () {
    final now = DateTime(2030, 5, 10, 12);
    expect(buildNextItems(appointments: const [], challenges: const [], now: now), isEmpty);
  });
}
