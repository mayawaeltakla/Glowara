import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/home_layout.dart';
import 'package:glowara/core/models/home_prayer.dart';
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
import 'package:glowara/core/services/device_location.dart';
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

Future<void> _pump(WidgetTester tester, AppState state, DeviceLocator locator) async {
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
        home: HomeScreen(locator: locator),
      ),
    ),
  );
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

class _FakeLocator implements DeviceLocator {
  _FakeLocator(this.outcome);

  final LocationOutcome outcome;
  int calls = 0;

  @override
  Future<LocationOutcome> locate() async {
    calls++;
    return outcome;
  }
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

  test('parsePrayerLoc accepts only valid coordinates', () {
    expect(parsePrayerLoc('33.51,36.28')?.lat, 33.51);
    expect(parsePrayerLoc('33.51,36.28')?.lon, 36.28);
    expect(parsePrayerLoc(null), isNull);
    expect(parsePrayerLoc('abc'), isNull);
    expect(parsePrayerLoc('33.5'), isNull);
    expect(parsePrayerLoc('95,10'), isNull);
    expect(parsePrayerLoc('10,200'), isNull);
    expect(parsePrayerLoc(encodePrayerLoc(33.51, 36.28))?.lat, 33.51);
  });

  test('the saved approximate location never enters an export file', () {
    expect(LocalDatabase.isExportableSetting(kPrayerLocKey), isFalse);
  });

  test('roundCoord keeps about a kilometre of precision', () {
    expect(roundCoord(33.513846), 33.51);
    expect(roundCoord(-6.84161), -6.84);
  });

  test('resolveHomePrayer uses the saved city without any permission, else the default', () {
    final now = DateTime.now();
    final aleppo = resolveHomePrayer(loc: null, cityId: 'aleppo', method: null, hanafi: false, now: now);
    expect(aleppo.gps, isFalse);
    expect(aleppo.cityAr, 'حلب');
    expect(aleppo.time.isAfter(now), isTrue);
    expect(<String>['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'], contains(aleppo.id));

    final unknown = resolveHomePrayer(loc: null, cityId: 'nowhere', method: 'bogus', hanafi: false, now: now);
    expect(unknown.cityAr, 'دمشق');

    final gps = resolveHomePrayer(loc: (lat: 33.51, lon: 36.28), cityId: 'aleppo', method: null, hanafi: true, now: now);
    expect(gps.gps, isTrue);
    expect(gps.cityAr, isEmpty);
  });

  test('a saved layout from before the prayer section gets it first', () {
    final l = HomeLayout.parse('{"order":["mood","dayGlow"],"hidden":[]}');
    expect(l.order.first, 'prayer');
    expect(l.order.toSet(), kHomeSections.toSet());
  });

  testWidgets('the prayer card is always on Home, from the saved city, with no permission asked', (tester) async {
    final locator = _FakeLocator(const LocationOutcome(LocationStatus.ok, lat: 1, lon: 1));
    await _pump(tester, state, locator);
    expect(find.byKey(const Key('home-prayer-card')), findsOneWidget);
    expect(find.textContaining('حسب: دمشق'), findsOneWidget);
    expect(find.byKey(const Key('home-prayer-allow')), findsOneWidget);
    expect(locator.calls, 0, reason: 'location must not be read before the tap');
  });

  testWidgets('allowing stores the rounded place and the card says it follows the location', (tester) async {
    final locator = _FakeLocator(const LocationOutcome(LocationStatus.ok, lat: 33.51, lon: 36.28));
    await _pump(tester, state, locator);
    await tester.ensureVisible(find.byKey(const Key('home-prayer-allow')));
    await tester.tap(find.byKey(const Key('home-prayer-allow')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(locator.calls, 1);
    expect(find.textContaining('حسب موقعك'), findsOneWidget);
    expect(find.byKey(const Key('home-prayer-off')), findsOneWidget);
    final saved = await tester.runAsync(() => state.settings.get<String>(kPrayerLocKey));
    expect(saved, '33.51,36.28');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a denied permission keeps the city card and shows a message', (tester) async {
    final locator = _FakeLocator(const LocationOutcome(LocationStatus.denied));
    await _pump(tester, state, locator);
    await tester.ensureVisible(find.byKey(const Key('home-prayer-allow')));
    await tester.tap(find.byKey(const Key('home-prayer-allow')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('لم يُمنح إذن الموقع. تستطيعين المحاولة لاحقًا.'), findsOneWidget);
    expect(find.byKey(const Key('home-prayer-card')), findsOneWidget);
    expect(find.textContaining('حسب: دمشق'), findsOneWidget);
    final saved = await tester.runAsync(() => state.settings.get<String>(kPrayerLocKey));
    expect(saved, isNull);
  });

  testWidgets('turning the location off deletes it and returns to the saved city', (tester) async {
    await tester.runAsync(() => state.settings.set(kPrayerLocKey, '33.51,36.28'));
    final locator = _FakeLocator(const LocationOutcome(LocationStatus.failed));
    await _pump(tester, state, locator);
    expect(find.textContaining('حسب موقعك'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('home-prayer-off')));
    await tester.tap(find.byKey(const Key('home-prayer-off')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('حسب: دمشق'), findsOneWidget);
    final saved = await tester.runAsync(() => state.settings.get<String>(kPrayerLocKey));
    expect(saved, isNull);
  });
}
