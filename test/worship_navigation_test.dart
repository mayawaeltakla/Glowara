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
import 'package:glowara/features/worship/adhkar_screen.dart';
import 'package:glowara/features/worship/dua_screen.dart';
import 'package:glowara/features/worship/prayer_times_screen.dart';
import 'package:glowara/features/worship/worship_screen.dart';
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

  testWidgets('the worship tab renders without any framework error', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(tester, state);
    await tester.tap(find.bySemanticsLabel('عبادتي'));
    await _settle(tester);
    expect(find.byType(WorshipScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('prayer times open as a real route and back returns to worship', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(tester, state);
    await tester.tap(find.bySemanticsLabel('عبادتي'));
    await _settle(tester);
    await tester.tap(find.byIcon(Icons.access_time_filled).first);
    await _settle(tester);
    expect(find.byType(PrayerTimesScreen), findsOneWidget);
    await _systemBack(tester);
    expect(find.byType(PrayerTimesScreen), findsNothing);
    expect(find.byType(WorshipScreen), findsOneWidget);
    handle.dispose();
  });

  testWidgets('dua and adhkar open from the worship list and back returns', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(tester, state);
    await tester.tap(find.bySemanticsLabel('عبادتي'));
    await _settle(tester);

    final dua = find.byIcon(Icons.front_hand_outlined);
    await tester.scrollUntilVisible(dua, 300, scrollable: find.descendant(of: find.byType(WorshipScreen), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(dua);
    await tester.tap(dua);
    await _settle(tester);
    expect(find.byType(DuaScreen), findsOneWidget);
    await _systemBack(tester);
    expect(find.byType(DuaScreen), findsNothing);

    final dhikr = find.byIcon(Icons.wb_twilight).first;
    await tester.ensureVisible(dhikr);
    await tester.tap(dhikr);
    await _settle(tester);
    expect(find.byType(AdhkarScreen), findsOneWidget);
    await _systemBack(tester);
    expect(find.byType(AdhkarScreen), findsNothing);
    expect(find.byType(WorshipScreen), findsOneWidget);
    handle.dispose();
  });

  testWidgets('adhkar URLs choose morning or evening', (tester) async {
    final router = await _pumpApp(tester, state);
    router.push('/adhkar/morning');
    await _settle(tester);
    expect(tester.widget<AdhkarScreen>(find.byType(AdhkarScreen)).morning, isTrue);
    router.pop();
    await _settle(tester);
    router.push('/adhkar/evening');
    await _settle(tester);
    expect(tester.widget<AdhkarScreen>(find.byType(AdhkarScreen)).morning, isFalse);
  });

  testWidgets('system back from a page opened over a tab closes that page first, not Today', (tester) async {
    final handle = tester.ensureSemantics();
    final router = await _pumpApp(tester, state);
    await tester.tap(find.bySemanticsLabel('عبادتي'));
    await _settle(tester);
    router.push('/quran');
    await _settle(tester);
    await _systemBack(tester);
    expect(find.byType(WorshipScreen), findsOneWidget);
    handle.dispose();
  });
}
