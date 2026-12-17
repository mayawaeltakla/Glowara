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
import 'dart:convert';
import 'dart:typed_data';
import 'package:glowara/features/vision/vision_screen.dart';
import 'package:glowara/core/widgets/photo_slot.dart';
import 'package:glowara/core/repositories/image_repository.dart';
import 'package:glowara/core/repositories/vision_repository.dart';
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





final Uint8List _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

GoRouter _router() => GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (context, state) => const VisionScreen()),
        GoRoute(path: '/vision/item/:id', builder: (context, state) => VisionItemScreen(itemId: state.pathParameters['id'] ?? 'new')),
      ],
    );

Future<void> _pump(WidgetTester tester, AppState state, {Size size = const Size(400, 9000), double scale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    AppStateProvider(
      state: state,
      child: MaterialApp.router(
        routerConfig: _router(),
        locale: Locale(state.locale),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppThemes.material('serene', Brightness.light, locale: state.locale, webFonts: false),
      ),
    ),
  );
  await tester.pump();
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await _settle(tester);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });
  tearDown(() => PhotoSlot.debugPicker = null);

  testWidgets('empty board, add a card (text required), photo slot appears only after the first save', (tester) async {
    final state = (await tester.runAsync(_state))!;
    PhotoSlot.debugPicker = () async => _png;
    await _pump(tester, state);
    expect(find.byKey(const Key('vb-empty')), findsOneWidget);
    await _tap(tester, 'vb-add');
    expect(find.byKey(const Key('vb-photo-hint')), findsOneWidget);
    await _tap(tester, 'vb-save');
    expect(find.text('اكتبي كلمة أو جملة.'), findsOneWidget);
    expect(await tester.runAsync(() => state.db.count('visionItems')), 0);

    await tester.enterText(find.byKey(const Key('vb-text')), 'بيت هادئ');
    await _tap(tester, 'vb-tone-2');
    await _tap(tester, 'vb-save');
    final items = (await tester.runAsync(() => VisionRepository(state.db).all(state.userId)))!;
    expect(items.single.text, 'بيت هادئ');
    expect(items.single.tone, 2);
    expect(find.byKey(const Key('vb-photo-hint')), findsNothing);
    expect(find.byKey(const Key('photo-add')), findsOneWidget);

    await _tap(tester, 'photo-add');
    expect(find.byKey(const Key('photo-image')), findsOneWidget);
    final photo = await tester.runAsync(() => ImageRepository(state.db).get(state.userId, items.single.id));
    expect(photo, isNotNull);
  });

  testWidgets('the board shows cards with their photo; deleting a card removes its photo too', (tester) async {
    final state = (await tester.runAsync(_state))!;
    late String id;
    await tester.runAsync(() async {
      final v = await VisionRepository(state.db).save(userId: state.userId, text: 'أسافر');
      id = v.id;
      await ImageRepository(state.db).set(userId: state.userId, ownerKind: 'vision', ownerId: id, bytes: _png);
    });
    await _pump(tester, state);
    expect(find.text('أسافر'), findsOneWidget);
    expect(find.byKey(Key('vb-photo-$id')), findsOneWidget);
    await _tap(tester, 'vb-tile-$id');
    await _tap(tester, 'vb-delete');
    await tester.tap(find.text('حذف').last);
    await _settle(tester);
    expect(await tester.runAsync(() => VisionRepository(state.db).byId(state.userId, id)), isNull);
    expect(await tester.runAsync(() => ImageRepository(state.db).get(state.userId, id)), isNull);
    expect(await tester.runAsync(() => state.db.count('images')), 0);
  });

  testWidgets('English at 320px and 1.4x text has no overflow with several cards', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await tester.runAsync(() async {
      final repo = VisionRepository(state.db);
      for (var i = 0; i < 5; i++) {
        await repo.save(userId: state.userId, text: 'A fairly long hope number $i that wraps', tone: i);
      }
    });
    await _pump(tester, state, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('My vision board'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
