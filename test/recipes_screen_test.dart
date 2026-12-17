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
import 'package:glowara/features/recipes/recipes_screen.dart';
import 'package:glowara/core/repositories/recipe_repository.dart';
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





GoRouter _router() => GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (context, state) => const RecipesScreen()),
        GoRoute(path: '/recipes/recipe/:id', builder: (context, state) => RecipeScreen(recipeId: state.pathParameters['id'] ?? 'new')),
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

  testWidgets('empty book, then add a recipe (title required) and see it listed', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('rc-empty')), findsOneWidget);
    await _tap(tester, 'rc-add');
    await _tap(tester, 'rc-save');
    expect(find.text('اكتبي اسم الوصفة.'), findsOneWidget);
    expect(await tester.runAsync(() => state.db.count('recipes')), 0);
    await tester.enterText(find.byKey(const Key('rc-title')), 'مجدرة');
    await tester.enterText(find.byKey(const Key('rc-ingredients')), '- عدس\n  أرز  \n\nبصل\nعدس');
    await tester.enterText(find.byKey(const Key('rc-steps')), 'اسلقي العدس ثم أضيفي الأرز.');
    await _tap(tester, 'rc-fav');
    await _tap(tester, 'rc-save');
    final list = (await tester.runAsync(() => RecipeRepository(state.db).all(state.userId)))!;
    expect(list.single.title, 'مجدرة');
    expect(list.single.ingredients, <String>['عدس', 'أرز', 'بصل']);
    expect(list.single.favorite, true);
    expect(find.text('مجدرة'), findsOneWidget);
    expect(find.text('3 مكوّنات'), findsOneWidget);
  });

  testWidgets('search and favourites filter', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await tester.runAsync(() async {
      final repo = RecipeRepository(state.db);
      await repo.save(userId: state.userId, title: 'شوربة عدس');
      await repo.save(userId: state.userId, title: 'كبسة', favorite: true);
    });
    await _pump(tester, state);
    await tester.enterText(find.byKey(const Key('rc-search')), 'عدس');
    await tester.pump();
    expect(find.text('شوربة عدس'), findsOneWidget);
    expect(find.text('كبسة'), findsNothing);
    await tester.enterText(find.byKey(const Key('rc-search')), 'zzz');
    await tester.pump();
    expect(find.byKey(const Key('rc-no-match')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('rc-search')), '');
    await _tap(tester, 'rc-fav-filter');
    expect(find.text('كبسة'), findsOneWidget);
    expect(find.text('شوربة عدس'), findsNothing);
  });

  testWidgets('editing keeps the recipe; deleting asks first', (tester) async {
    final state = (await tester.runAsync(_state))!;
    final r = (await tester.runAsync(() => RecipeRepository(state.db).save(userId: state.userId, title: 'فتّة', ingredientsText: 'خبز')))!;
    await _pump(tester, state);
    await _tap(tester, 'rc-card-${r.id}');
    expect(find.text('تعديل الوصفة'), findsWidgets);
    await tester.enterText(find.byKey(const Key('rc-title')), 'فتّة حمص');
    await _tap(tester, 'rc-save');
    final updated = (await tester.runAsync(() => RecipeRepository(state.db).byId(state.userId, r.id)))!;
    expect(updated.title, 'فتّة حمص');
    expect(updated.createdAt, r.createdAt);

    await _tap(tester, 'rc-card-${r.id}');
    await _tap(tester, 'rc-delete');
    await tester.tap(find.text('حذف').last);
    await _settle(tester);
    expect(await tester.runAsync(() => RecipeRepository(state.db).byId(state.userId, r.id)), isNull);
  });

  testWidgets('English at 320px and 1.4x text has no overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await tester.runAsync(() => RecipeRepository(state.db).save(userId: state.userId, title: 'A very long recipe name that goes on and on', favorite: true));
    await _pump(tester, state, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('My recipe book'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
