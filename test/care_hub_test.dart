import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/app.dart';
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
import 'package:glowara/features/care/care_hub_screen.dart';
import 'package:glowara/features/care/care_screen.dart';
import 'package:glowara/features/habits/habits_screen.dart';
import 'package:glowara/features/routines/routines_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/test_db.dart';

Future<AppState> _loggedInState() async {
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

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<GoRouter> _pumpApp(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = createAppRouter();
  await tester.pumpWidget(
    AppStateProvider(
      state: state,
      child: MaterialApp.router(
        routerConfig: router,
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
      ),
    ),
  );
  await _settle(tester);
  return router;
}

Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await _settle(tester);
}


void main() {
  late AppState state;

  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    state = await _loggedInState();
  });

  testWidgets('the care tab is one page with sections for routines, habits and self-care', (tester) async {
    final router = await _pumpApp(tester, state);
    router.go('/care');
    await _settle(tester);
    expect(find.byType(CareHubScreen), findsOneWidget);
    expect(find.byKey(const Key('care-hub-routines')), findsOneWidget);
    expect(find.byKey(const Key('care-hub-habits')), findsOneWidget);
    expect(find.byKey(const Key('care-hub-self')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('each section opens its own screen and back returns to the page', (tester) async {
    final router = await _pumpApp(tester, state);
    router.go('/care');
    await _settle(tester);
    final cases = <String, Type>{
      'care-hub-routines': RoutinesScreen,
      'care-hub-habits': HabitsScreen,
      'care-hub-self': CareScreen,
    };
    for (final e in cases.entries) {
      await tester.tap(find.byKey(Key(e.key)));
      await _settle(tester);
      expect(find.byType(e.value), findsOneWidget, reason: e.key);
      await _systemBack(tester);
      expect(find.byType(CareHubScreen), findsOneWidget, reason: 'back from ${e.key}');
    }
  });

  testWidgets('the self-care screen has a back arrow when opened from the page', (tester) async {
    final router = await _pumpApp(tester, state);
    router.go('/care');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('care-hub-self')));
    await _settle(tester);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await _settle(tester);
    expect(find.byType(CareHubScreen), findsOneWidget);
  });
}
