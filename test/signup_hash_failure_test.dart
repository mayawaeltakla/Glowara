import 'package:flutter/material.dart';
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
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/test_db.dart';

/// If hashing fails during sign-up the screen must show an error and become usable
/// again, never stay in the loading state.
void main() {
  late AppState state;

  setUp(() async {
    await initializeDateFormatting('ar');
    final db = await openTestDatabase();
    final settings = SettingsRepository(db);
    state = AppState(
      db: db,
      auth: AuthRepository(db, iterations: 0), // اشتقاق يفشل دائمًا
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
  });

  Future<GoRouter> pumpSignup(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = createAppRouter(initialLocation: '/signup');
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
    await tester.pump(const Duration(seconds: 1));
    return router;
  }

  Future<void> fill(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), 'maya@example.com');
    await tester.enterText(fields.at(2), 'secret1');
    await tester.enterText(fields.at(3), 'secret1');
  }

  testWidgets('a hashing failure shows an error and leaves the button usable', (tester) async {
    await pumpSignup(tester);
    await fill(tester);
    await tester.ensureVisible(find.byKey(const Key('signup-age-confirm')));
    await tester.tap(find.byKey(const Key('signup-age-confirm')));
    await tester.pump();
    await tester.ensureVisible(find.byType(ElevatedButton));
    await tester.tap(find.byType(ElevatedButton));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('تعذّر إنشاء الحساب. حاولي مرة أخرى.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed, isNotNull);
    expect(state.user, isNull);
  });
}
