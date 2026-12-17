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
import 'package:glowara/core/services/prayer_service.dart';
import 'package:glowara/features/worship/prayer_times_screen.dart';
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
  await state.setLocale('ar');
  return state;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _pump(WidgetTester tester, AppState state, DateTime now) async {
  tester.view.physicalSize = const Size(400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
        home: PrayerTimesScreen(now: now),
      ),
    ),
  );
  await _settle(tester);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  final city = prayerCityById('damascus');
  final day = computePrayerDay(city: city, method: 'egyptian', hanafi: false, date: DateTime(2026, 12, 14, 12));

  testWidgets('shows the next prayer with a countdown, in Arabic', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, day.dhuhr.add(const Duration(minutes: 1)));
    final t = tester.widget<Text>(find.byKey(const Key('pt-next'))).data!;
    expect(t.startsWith('الصلاة القادمة: العصر بعد'), isTrue, reason: t);
    expect(t.contains('{'), isFalse, reason: 'every placeholder filled');
    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('اتجاه القبلة'), findsOneWidget);
  });

  testWidgets('after isha it says tomorrow\'s fajr instead of "done for today"', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, day.isha.add(const Duration(minutes: 5)));
    final t = tester.widget<Text>(find.byKey(const Key('pt-next'))).data!;
    expect(t.contains('الفجر غدًا'), isTrue, reason: t);
  });

  testWidgets('English users get English labels, city names and method names', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => state.setLocale('en'));
    await _pump(tester, state, day.dhuhr.add(const Duration(minutes: 1)));
    final t = tester.widget<Text>(find.byKey(const Key('pt-next'))).data!;
    expect(t.startsWith('Next prayer: Asr in'), isTrue, reason: t);
    expect(find.text('Fajr'), findsOneWidget);
    expect(find.text('Qibla direction'), findsOneWidget);
    expect(find.textContaining('الصلاة'), findsNothing, reason: 'no Arabic left on the English screen');
  });

  testWidgets('no overflow at 320px with large text', (tester) async {
    final state = (await tester.runAsync(_state))!;
    tester.view.physicalSize = const Size(320, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppStateProvider(
        state: state,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(320, 3000), textScaler: TextScaler.linear(1.4)),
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
            home: PrayerTimesScreen(now: day.asr),
          ),
        ),
      ),
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });
}
