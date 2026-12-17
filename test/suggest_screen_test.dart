import 'dart:io';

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
import 'package:glowara/features/suggest/suggest_screen.dart';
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

Future<void> _pump(WidgetTester tester, AppState state, {Future<void> Function(String)? onShare, double w = 400}) async {
  tester.view.physicalSize = Size(w, 9000);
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
        home: SuggestScreen(onShare: onShare),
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

  test('buildSuggestionText lists ideas and trims the note', () {
    final t = buildSuggestionText(ideaTitles: const <String>['أ', 'ب'], note: '  كلمة  ');
    expect(t, contains('• أ'));
    expect(t, contains('• ب'));
    expect(t, endsWith('كلمة'));
    final long = buildSuggestionText(ideaTitles: const <String>[], note: 'x' * 900);
    expect(long.length, lessThan(700));
  });

  testWidgets('empty share is refused; max three ideas; share passes text; nothing stored', (tester) async {
    final state = (await tester.runAsync(_state))!;
    final shared = <String>[];
    await _pump(tester, state, onShare: (t) async => shared.add(t));
    await tester.tap(find.byKey(const Key('sg-share')));
    await _settle(tester);
    expect(find.text('اختاري فكرة أو اكتبي كلمة أولًا'), findsOneWidget);
    expect(shared, isEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));

    for (final id in <String>['sync', 'widgets', 'family', 'budget']) {
      await tester.tap(find.byKey(Key('sg-idea-$id')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('يمكنك اختيار 3 فقط'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('sg-text')), 'شكرًا');
    await tester.tap(find.byKey(const Key('sg-share')));
    await _settle(tester);
    expect(shared.length, 1);
    expect(shared.first, contains('مزامنة بين أجهزتي'));
    expect(shared.first, isNot(contains('ميزانية')));
    expect(shared.first, contains('شكرًا'));
  });

  testWidgets('English and narrow large-text layout do not overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, state, w: 320);
    expect(find.text('Suggest a feature'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('screen source has no network, storage or analytics', () {
    final src = File('lib/features/suggest/suggest_screen.dart').readAsStringSync();
    for (final w in <String>['http', 'usage', 'assistant', 'db.', 'Repository']) {
      expect(src.contains(w), isFalse, reason: w);
    }
  });
}
