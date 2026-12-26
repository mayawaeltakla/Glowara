import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/db/collection_registry.dart';
import 'package:glowara/core/db/local_database.dart';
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
import 'package:glowara/core/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_db.dart';

/// حذف الحساب على مستوى التطبيق: ما وعدت به سياسة الخصوصية
/// ("حذف الحساب يمسح بياناتك من الجهاز"). بدون اختبار هذا الوعد غير مُثبت.
AppState _state(LocalDatabase db) {
  final settings = SettingsRepository(db);
  return AppState(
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
}

Future<int> _totalRecords(LocalDatabase db) async {
  var total = 0;
  for (final name in LocalDatabase.collections) {
    total += await db.count(name);
  }
  return total;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalDatabase db;
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    db = await openTestDatabase();
    state = _state(db);
  });

  test('deleting the only account leaves no records and no saved location', () async {
    final result = await state.register(email: 'maya@example.com', password: 'secret1', name: 'مايا');
    final id = result.user!.id;
    await state.initialize();

    await db.put('journals', 'j1', <String, dynamic>{'id': 'j1', 'userId': id, 'text': 'سر'});
    await db.put('cycleDays', '${id}_2026-11-01', <String, dynamic>{'id': '${id}_2026-11-01', 'userId': id});
    await db.put('appointments', 'a1', <String, dynamic>{'id': 'a1', 'userId': id});
    await db.setSetting(kPrayerLocKey, '33.51,36.29');
    await db.setSetting('locale', 'en');

    await state.deleteAccount();

    expect(state.user, isNull);
    expect(await _totalRecords(db), 0);
    expect(await db.getSetting(kPrayerLocKey), isNull);
    expect(await db.getSetting('locale'), isNull);
  });

  test('deleting one of two accounts keeps the other account and device settings', () async {
    final a = (await state.register(email: 'a@x.co', password: 'secret1', name: 'A')).user!;
    await state.logout();
    final b = (await state.register(email: 'b@x.co', password: 'secret1', name: 'B')).user!;
    await state.logout();
    await state.login(email: 'a@x.co', password: 'secret1');
    await state.initialize();

    await db.put('journals', 'ja', <String, dynamic>{'id': 'ja', 'userId': a.id});
    await db.put('journals', 'jb', <String, dynamic>{'id': 'jb', 'userId': b.id});
    await db.setSetting('locale', 'en');

    await state.deleteAccount();

    expect(await db.byId('journals', 'ja', (m) => m), isNull);
    expect(await db.byId('journals', 'jb', (m) => m), isNotNull);
    expect(await db.getSetting('locale'), 'en');
  });

  test('clearAllData wipes every registered collection and the settings', () async {
    await state.register(email: 'maya@example.com', password: 'secret1', name: 'مايا');
    await state.initialize();
    for (final spec in CollectionRegistry.specs) {
      if (spec.ownership == CollectionOwnership.account) continue;
      await db.put(spec.name, 'k_${spec.name}', <String, dynamic>{'id': 'k_${spec.name}', 'userId': 'u'});
    }
    await db.setSetting(kPrayerLocKey, '33.51,36.29');

    await state.clearAllData();

    expect(await _totalRecords(db), 0);
    expect(await db.getSetting(kPrayerLocKey), isNull);
  });
}
