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
import 'package:glowara/features/appointments/appointments_screen.dart';
import 'package:glowara/core/models/appointment_models.dart';
import 'package:glowara/core/repositories/appointment_repository.dart';
import 'package:glowara/core/services/notification_service.dart';
import 'package:glowara/core/services/reminder_types.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/test_db.dart';

class FakeScheduler implements ReminderScheduler {
  List<OneOffReminder> last = const <OneOffReminder>[];
  int calls = 0;
  @override
  Future<void> apply(ReminderSettings settings, {required bool arabic, PrayerPlan? prayer, List<OneOffReminder> oneOff = const <OneOffReminder>[]}) async {
    calls++;
    last = oneOff;
  }
}

FakeScheduler _fake = FakeScheduler();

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
    scheduler: _fake,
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





final DateTime _now = DateTime(2026, 12, 15, 10);

GoRouter _router() => GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (context, state) => AppointmentsScreen(now: _now)),
        GoRoute(
          path: '/appointments/item/:id',
          builder: (context, state) => AppointmentScreen(
            appointmentId: state.pathParameters['id'] ?? 'new',
            now: _now,
            debugPickDate: (_) async => DateTime(2026, 12, 20),
            debugPickTime: (_) async => const TimeOfDay(hour: 14, minute: 30),
          ),
        ),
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
  setUp(() => _fake = FakeScheduler());
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  testWidgets('empty list, then add an appointment with a reminder: saved and scheduled', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    expect(find.byKey(const Key('ap-empty')), findsOneWidget);
    await _tap(tester, 'ap-add');
    await _tap(tester, 'ap-save');
    expect(find.text('اكتبي ما هو الموعد.'), findsOneWidget);
    expect(await tester.runAsync(() => state.db.count('appointments')), 0);

    await tester.enterText(find.byKey(const Key('ap-title')), 'طبيبة الأسنان');
    await _tap(tester, 'ap-date');
    await _tap(tester, 'ap-time');
    await _tap(tester, 'ap-remind-60');
    expect(find.text('قد يظهر عنوان الموعد في الإشعار على شاشة القفل.'), findsOneWidget);
    final before = _fake.calls;
    await _tap(tester, 'ap-save');
    final list = (await tester.runAsync(() => AppointmentRepository(state.db).all(state.userId)))!;
    expect(list.single.title, 'طبيبة الأسنان');
    expect(list.single.when, DateTime(2026, 12, 20, 14, 30));
    expect(list.single.remindMinutes, 60);
    expect(_fake.calls, greaterThan(before));
    expect(_fake.last.single.at, DateTime(2026, 12, 20, 13, 30));
    expect(_fake.last.single.title, 'موعد: طبيبة الأسنان');
    expect(find.text('طبيبة الأسنان'), findsOneWidget);
  });

  testWidgets('deleting asks first, removes the appointment and its scheduled reminder', (tester) async {
    final state = (await tester.runAsync(_state))!;
    final a = (await tester.runAsync(() => AppointmentRepository(state.db).save(userId: state.userId, title: 'فحص', when: DateTime(2026, 12, 22, 9), remindMinutes: 15)))!;
    await tester.runAsync(state.refreshReminders);
    expect(_fake.last.length, 1);
    await _pump(tester, state);
    await _tap(tester, 'ap-card-${a.id}');
    await _tap(tester, 'ap-delete');
    await tester.tap(find.text('حذف').last);
    await _settle(tester);
    expect(await tester.runAsync(() => AppointmentRepository(state.db).byId(state.userId, a.id)), isNull);
    expect(_fake.last, isEmpty);
  });

  testWidgets('a reminder time that has already passed shows a note', (tester) async {
    final state = (await tester.runAsync(_state))!;
    await _pump(tester, state);
    await _tap(tester, 'ap-add');
    await _tap(tester, 'ap-remind-1440'); // الموعد غدًا 9:00 والتذكير قبله بيوم = قبل الآن
    expect(find.byKey(const Key('ap-remind-passed')), findsOneWidget);
  });

  testWidgets('English at 320px and 1.4x text has no overflow', (tester) async {
    final state = (await tester.runAsync(() => _state(locale: 'en')))!;
    await tester.runAsync(() => AppointmentRepository(state.db).save(userId: state.userId, title: 'A very long appointment title that wraps around', when: DateTime(2026, 12, 22, 9), remindMinutes: 15));
    await _pump(tester, state, size: const Size(320, 9000), scale: 1.4);
    expect(find.text('My appointments'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
