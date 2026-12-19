import 'dart:convert';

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
import 'package:glowara/core/services/assistant_client.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/features/assistant/assistant_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

const String _url = 'https://assistant.example.test/chat';

Future<void> _pump(WidgetTester tester, AppState state, {http.Client? client}) async {
  tester.view.physicalSize = const Size(400, 900);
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
        home: AssistantScreen(client: client),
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

  tearDown(() => AssistantClient.debugEndpoint = null);

  testWidgets('a build without a proxy address says the assistant is unavailable', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('as-unavailable')), findsOneWidget);
    expect(find.byKey(const Key('as-input')), findsNothing);
  });

  testWidgets('consent first: it explains what is sent, and "not now" stores no consent', (tester) async {
    AssistantClient.debugEndpoint = _url;
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('as-consent')), findsOneWidget);
    expect(find.textContaining('لا مهامك ولا عاداتك ولا مذكراتك'), findsOneWidget);
    expect(find.byKey(const Key('as-input')), findsNothing);
    await tester.tap(find.byKey(const Key('as-consent-no')));
    await _settle(tester);
    expect(await tester.runAsync(() => state.settings.get<String>(kAssistantConsentKey)), '0');
  });

  testWidgets('after consent a chat works, sends only what was typed, and can be withdrawn', (tester) async {
    AssistantClient.debugEndpoint = _url;
    final state = (await tester.runAsync(_state))!;
    final bodies = <String>[];
    final mock = MockClient((req) async {
      bodies.add(req.body);
      return http.Response(jsonEncode(<String, String>{'reply': 'خطوة صغيرة: ابدئي بأسهل مهمة.'}), 200, headers: <String, String>{'content-type': 'application/json; charset=utf-8'});
    });
    await _pump(tester, state, client: mock);
    await tester.tap(find.byKey(const Key('as-consent-yes')));
    await _settle(tester);
    expect(find.byKey(const Key('as-input')), findsOneWidget);
    expect(find.byKey(const Key('as-empty')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('as-input')), 'يومي مزدحم');
    await tester.tap(find.byKey(const Key('as-send')));
    await _settle(tester);
    expect(find.text('يومي مزدحم'), findsOneWidget);
    expect(find.text('خطوة صغيرة: ابدئي بأسهل مهمة.'), findsOneWidget);
    expect(bodies, hasLength(1));
    final sent = jsonDecode(bodies.single) as Map<String, dynamic>;
    expect((sent['m'] as List).single, <String, String>{'r': 'user', 'c': 'يومي مزدحم'});
    expect(bodies.single.contains('Call the clinic'), isFalse, reason: 'no app data');
    expect(bodies.single.contains('مايا'), isFalse, reason: 'no name');
    expect(bodies.single.contains('maya@example.com'), isFalse, reason: 'no email');

    await tester.ensureVisible(find.byKey(const Key('as-withdraw')));
    await tester.tap(find.byKey(const Key('as-withdraw')));
    await _settle(tester);
    expect(find.byKey(const Key('as-consent')), findsOneWidget);
    expect(find.text('يومي مزدحم'), findsNothing, reason: 'chat cleared');
    expect(await tester.runAsync(() => state.settings.get<String>(kAssistantConsentKey)), '0');
  });

  testWidgets('a failed send removes the failed turn, restores the text and a retry keeps the roles alternating', (tester) async {
    AssistantClient.debugEndpoint = _url;
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => state.settings.set(kAssistantConsentKey, '1'));
    final bodies = <List<Map<String, dynamic>>>[];
    var call = 0;
    final mock = MockClient((req) async {
      call++;
      final m = ((jsonDecode(req.body) as Map<String, dynamic>)['m'] as List<dynamic>).cast<Map<String, dynamic>>();
      bodies.add(m);
      if (call == 2) throw http.ClientException('offline'); // the second message fails
      return http.Response(jsonEncode(<String, String>{'reply': 'ردّ $call'}), 200);
    });
    await _pump(tester, state, client: mock);
    Future<void> say(String t) async {
      await tester.enterText(find.byKey(const Key('as-input')), t);
      await tester.tap(find.byKey(const Key('as-send')));
      await _settle(tester);
    }

    await say('الأولى'); // ok
    await say('الثانية'); // fails
    expect(find.byKey(const Key('as-error')), findsOneWidget);
    String bubble(int i) => tester
        .widget<SelectableText>(find.descendant(of: find.byKey(Key('as-bubble-$i'), skipOffstage: false), matching: find.byType(SelectableText, skipOffstage: false), skipOffstage: false))
        .data!;
    expect(tester.widget<TextField>(find.byKey(const Key('as-input'))).controller!.text, 'الثانية', reason: 'the text is back in the input field');
    expect(find.byKey(const Key('as-bubble-2'), skipOffstage: false), findsNothing, reason: 'the failed turn is not left in the history');
    expect(bubble(0), 'الأولى', reason: 'earlier successful turns are kept');
    expect(bubble(1), 'ردّ 1');

    await tester.tap(find.byKey(const Key('as-send'))); // retry with the restored text
    await _settle(tester);
    expect(bodies.length, 3);
    for (final m in bodies) {
      for (var i = 0; i < m.length; i++) {
        expect(m[i]['r'], i.isEven ? 'user' : 'assistant', reason: 'roles alternate in every request: $m');
      }
      expect(m.last['r'], 'user');
    }
    expect(bodies[2].map((x) => x['c']).toList(), <String>['الأولى', 'ردّ 1', 'الثانية']);
    expect(find.byKey(const Key('as-error')), findsNothing);
  });

  testWidgets('a limit reply shows a gentle message and puts the typed text back', (tester) async {
    AssistantClient.debugEndpoint = _url;
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => state.settings.set(kAssistantConsentKey, '1'));
    final mock = MockClient((req) async => http.Response('{"error":"limit"}', 429));
    await _pump(tester, state, client: mock);
    await tester.enterText(find.byKey(const Key('as-input')), 'مرحبا');
    await tester.tap(find.byKey(const Key('as-send')));
    await _settle(tester);
    expect(find.byKey(const Key('as-error')), findsOneWidget);
    expect(find.textContaining('الحد اليومي'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('as-input'))).controller!.text, 'مرحبا');
  });

  testWidgets('withdrawing consent also clears the unsent text in the input field', (tester) async {
    AssistantClient.debugEndpoint = _url;
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => state.settings.set(kAssistantConsentKey, '1'));
    final mock = MockClient((req) async => http.Response(jsonEncode(<String, String>{'reply': 'ok'}), 200));
    await _pump(tester, state, client: mock);
    await tester.enterText(find.byKey(const Key('as-input')), 'نص لم يُرسَل');
    await tester.ensureVisible(find.byKey(const Key('as-withdraw')));
    await tester.tap(find.byKey(const Key('as-withdraw')));
    await _settle(tester);
    expect(find.byKey(const Key('as-consent')), findsOneWidget);
    await tester.tap(find.byKey(const Key('as-consent-yes')));
    await _settle(tester);
    expect(tester.widget<TextField>(find.byKey(const Key('as-input'))).controller!.text, isEmpty);
    expect(find.text('نص لم يُرسَل'), findsNothing);
  });

  testWidgets('when the free quota is used up the screen says the assistant is temporarily unavailable', (tester) async {
    AssistantClient.debugEndpoint = _url;
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() => state.settings.set(kAssistantConsentKey, '1'));
    final mock = MockClient((req) async => http.Response('{"error":"quota"}', 429));
    await _pump(tester, state, client: mock);
    await tester.enterText(find.byKey(const Key('as-input')), 'مرحبا');
    await tester.tap(find.byKey(const Key('as-send')));
    await _settle(tester);
    expect(find.byKey(const Key('as-error')), findsOneWidget);
    expect(find.textContaining('الحصة المجانية'), findsOneWidget);
  });
}
