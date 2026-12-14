import 'dart:typed_data';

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
import 'package:glowara/features/moment/moment_card.dart';
import 'package:glowara/features/moment/moment_screen.dart';
import 'package:glowara/core/models/moment_models.dart';
import 'package:glowara/core/repositories/moment_repository.dart';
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

class _FakeSharer extends MomentSharer {
  _FakeSharer();
  final List<String> shared = <String>[];
  @override
  Future<Uint8List?> capture(GlobalKey boundaryKey) async => Uint8List.fromList(<int>[1, 2, 3]);
  @override
  Future<void> share(Uint8List png, String name) async => shared.add(name);
}

final DateTime _morning = DateTime(2026, 12, 14, 9);
final DateTime _night = DateTime(2026, 12, 14, 20);

Future<void> _pump(WidgetTester tester, AppState state, DateTime now, MomentSharer sharer) async {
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
        home: MomentScreen(key: ValueKey<DateTime>(now), now: now, sharer: sharer),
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

  testWidgets('opens on the morning prompt before 15:00 and on the evening prompt after', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, _morning, _FakeSharer());
    expect(find.text(momentPrompt('morning', 'ar', _morning)), findsOneWidget);
    expect(find.byKey(const Key('moment-card-line')), findsNothing, reason: 'no card until something is written');
    await _pump(tester, state, _night, _FakeSharer());
    expect(find.text(momentPrompt('evening', 'ar', _night)), findsOneWidget);
  });

  testWidgets('a suggestion chip fills the input; saving shows the card and stores the line', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, _morning, _FakeSharer());
    await tester.tap(find.byKey(const Key('moment-chip-0')));
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const Key('moment-input'))).controller!.text, momentSuggestions('morning', 'ar')[0]);
    await tester.tap(find.byKey(const Key('moment-save')));
    await _settle(tester);
    expect(find.byKey(const Key('moment-card-line')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('moment-card-line'))).data, momentSuggestions('morning', 'ar')[0]);
    expect(find.text(momentPhrase('ar', _morning)), findsOneWidget);
    final saved = await tester.runAsync(() => MomentRepository(state.db).forDay(state.userId, _morning));
    expect(saved!.morning, momentSuggestions('morning', 'ar')[0]);
    expect(saved.evening, isNull);
  });

  testWidgets('empty input saves nothing', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, _morning, _FakeSharer());
    await tester.tap(find.byKey(const Key('moment-save')));
    await _settle(tester);
    expect(await tester.runAsync(() => state.db.count('moments')), 0);
  });

  testWidgets('morning and evening are separate; switching shows each line', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state, _morning, _FakeSharer());
    await tester.enterText(find.byKey(const Key('moment-input')), 'هدوء');
    await tester.tap(find.byKey(const Key('moment-save')));
    await _settle(tester);
    await tester.tap(find.text('المساء'));
    await _settle(tester);
    expect(tester.widget<TextField>(find.byKey(const Key('moment-input'))).controller!.text, isEmpty);
    expect(find.byKey(const Key('moment-card-line')), findsNothing);
    await tester.enterText(find.byKey(const Key('moment-input')), 'صحتي');
    await tester.tap(find.byKey(const Key('moment-save')));
    await _settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('moment-card-line'))).data, 'صحتي');
    final saved = await tester.runAsync(() => MomentRepository(state.db).forDay(state.userId, _morning));
    expect(saved!.morning, 'هدوء');
    expect(saved.evening, 'صحتي');
  });

  testWidgets('sharing hands only the card image and a clear file name to the sharer', (tester) async {
    final state = (await tester.runAsync(_state))!;
    final sharer = _FakeSharer();
    await _pump(tester, state, _morning, sharer);
    await tester.enterText(find.byKey(const Key('moment-input')), 'خطوة');
    await tester.tap(find.byKey(const Key('moment-save')));
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('moment-share')));
    await tester.tap(find.byKey(const Key('moment-share')));
    await _settle(tester);
    expect(sharer.shared, <String>['glowara-moment-2026-12-14-morning.png']);
  });

  testWidgets('past lines are listed quietly', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => MomentRepository(state.db).setLine(userId: state.userId, day: DateTime(2026, 12, 12), kind: 'evening', text: 'شكرًا للهدوء'));
    await _pump(tester, state, _morning, _FakeSharer());
    expect(find.byKey(const Key('moment-past-2026-12-12')), findsOneWidget);
    expect(find.textContaining('شكرًا للهدوء'), findsOneWidget);
  });
}
