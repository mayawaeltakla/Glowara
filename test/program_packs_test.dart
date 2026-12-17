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
import 'package:glowara/features/programs/programs_screen.dart';
import 'package:glowara/core/models/program_models.dart';
import 'package:glowara/core/models/program_pack.dart';
import 'package:glowara/core/repositories/program_repository.dart';
import 'package:go_router/go_router.dart';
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





final DateTime _d1 = DateTime(2026, 12, 15);
final DateTime _d2 = DateTime(2026, 12, 16);

GoRouter _router(DateTime now) => GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (context, state) => const ProgramsScreen()),
        GoRoute(path: '/programs/:id', builder: (context, state) => ProgramScreen(programId: state.pathParameters['id']!, now: now)),
      ],
    );

Future<void> _pumpApp(WidgetTester tester, AppState state, Widget? home, {DateTime? now, Size size = const Size(400, 9000), double scale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  const delegates = <LocalizationsDelegate<dynamic>>[
    AppLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];
  final theme = AppThemes.material('serene', Brightness.light, locale: state.locale, webFonts: false);
  await tester.pumpWidget(
    AppStateProvider(
      state: state,
      child: home != null
          ? MaterialApp(locale: Locale(state.locale), localizationsDelegates: delegates, supportedLocales: AppLocalizations.supportedLocales, theme: theme, home: home)
          : MaterialApp.router(routerConfig: _router(now ?? _d1), locale: Locale(state.locale), localizationsDelegates: delegates, supportedLocales: AppLocalizations.supportedLocales, theme: theme),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await _settle(tester);
}

const String _good = '''GLOWARA-PACK 1
issuer: مركز النور
title: أسبوع الامتنان
intro: خطوات قصيرة للامتنان.
1. اكتبي ثلاثة أشياء تشكرين عليها.
2. اشكري شخصًا بكلمة.
3. تأمّلي في نعمة صغيرة.
''';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });
  setUp(() => importedPrograms = <ProgramDef>[]);

  test('a good pack parses; the id is stable and has no underscore', () {
    final a = parseProgramPack(_good);
    final b = parseProgramPack('$_good\n');
    expect(a.error, isNull);
    expect(a.pack!.steps.length, 3);
    expect(a.pack!.issuer, 'مركز النور');
    expect(a.pack!.id, b.pack!.id);
    expect(a.pack!.id.contains('_'), isFalse);
  });

  test('bad packs are rejected as a whole', () {
    PackError? e(String s) => parseProgramPack(s).error;
    expect(e('hello'), PackError.header);
    expect(e('x' * 9000), PackError.tooBig);
    expect(e(_good.replaceAll('مركز النور', 'see https://evil.example')), PackError.forbidden);
    expect(e(_good.replaceAll('أسبوع الامتنان', '<b>x</b>')), PackError.forbidden);
    expect(e(_good.replaceAll('2. اشكري', '3. اشكري')), PackError.steps);
    expect(e(_good.replaceAll('issuer: مركز النور\n', '')), PackError.issuer);
    expect(e(_good.replaceAll('3. تأمّلي في نعمة صغيرة.\n', '')), PackError.steps);
    expect(e('$_good\nسطر غريب'), PackError.stepText);
    expect(e(_good.replaceAll('اكتبي ثلاثة', 'ا' * 250)), PackError.stepText);
  });

  testWidgets('import flow: check shows issuer, add puts it in the list, remove deletes it', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pumpApp(tester, state, null);
    await _tap(tester, 'pg-import');
    await tester.enterText(find.byKey(const Key('pg-pack-text')), 'garbage');
    await _tap(tester, 'pg-pack-check');
    expect(find.byKey(const Key('pg-pack-error')), findsOneWidget);
    expect(await tester.runAsync(() => ProgramRepository(state.db).packs(state.userId)), isEmpty);

    await tester.enterText(find.byKey(const Key('pg-pack-text')), _good);
    await _tap(tester, 'pg-pack-check');
    expect(find.text('من: مركز النور'), findsOneWidget);
    expect(await tester.runAsync(() => ProgramRepository(state.db).packs(state.userId)), isEmpty);
    await _tap(tester, 'pg-pack-add');
    final packs = (await tester.runAsync(() => ProgramRepository(state.db).packs(state.userId)))!;
    expect(packs.length, 1);
    expect(find.byKey(Key('pg-card-${packs.first.id}')), findsOneWidget);
    expect(find.byKey(Key('pg-issuer-${packs.first.id}')), findsOneWidget);

    await _tap(tester, 'pg-card-${packs.first.id}');
    await _tap(tester, 'pg-start');
    await _tap(tester, 'pg-done');
    expect(find.byKey(const Key('pg-wait')), findsOneWidget);
    await _tap(tester, 'pg-remove-pack');
    await tester.tap(find.text('حذف الحزمة').last);
    await _settle(tester);
    expect(await tester.runAsync(() => ProgramRepository(state.db).packs(state.userId)), isEmpty);
    expect(await tester.runAsync(() => state.db.count('programRuns')), 0);
    expect(find.byKey(Key('pg-card-${packs.first.id}')), findsNothing);
  });

  test('import is idempotent and capped', () async {
    final db = await openTestDatabase();
    final repo = ProgramRepository(db);
    final pack = parseProgramPack(_good).pack!;
    expect(await repo.importPack('u1', pack), isTrue);
    expect(await repo.importPack('u1', pack), isTrue);
    expect((await repo.packs('u1')).length, 1);
    expect((await repo.packs('u2')), isEmpty);
    for (var i = 0; i < kPackMaxPerUser; i++) {
      final p = parseProgramPack(_good.replaceAll('أسبوع الامتنان', 'برنامج $i')).pack!;
      await repo.importPack('u1', p);
    }
    final extra = parseProgramPack(_good.replaceAll('أسبوع الامتنان', 'زائد')).pack!;
    expect(await repo.importPack('u1', extra), isFalse);
    expect((await repo.packs('u1')).length, kPackMaxPerUser);
  });

  testWidgets('narrow large-text layout with an imported pack does not overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await tester.runAsync(() async => ProgramRepository(state.db).importPack(state.userId, parseProgramPack(_good).pack!));
    await _pumpApp(tester, state, null, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('From: مركز النور'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('pack code does not touch other features', () {
    for (final f in <String>['lib/core/models/program_pack.dart', 'lib/core/repositories/program_repository.dart']) {
      final src = File(f).readAsStringSync();
      for (final w in <String>['dart:io', 'http', 'TaskRepository', 'JournalRepository', 'HealthRepository', 'cycle', 'corner']) {
        expect(src.contains(w), isFalse, reason: '$f $w');
      }
    }
  });
}
