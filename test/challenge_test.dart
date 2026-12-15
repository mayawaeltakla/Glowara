import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/models/challenge_models.dart';
import 'package:glowara/core/repositories/challenge_repository.dart';

import 'support/test_db.dart';

void main() {
  final today = DateTime(2026, 12, 15);

  test('window math: day number, end date, phases', () async {
    final db = await openTestDatabase();
    final c = await ChallengeRepository(db).create(userId: 'u1', title: 'x', days: 7, today: today);
    expect(c.dayNumber(today), 1);
    expect(c.dayNumber(DateTime(2026, 12, 21)), 7);
    expect(c.dayNumber(DateTime(2026, 12, 22)), isNull);
    expect(c.dayNumber(DateTime(2026, 12, 14)), isNull);
    expect(c.endDate, DateTime(2026, 12, 21));
    expect(c.phase(DateTime(2026, 12, 21)), ChallengePhase.active);
    expect(c.phase(DateTime(2026, 12, 22)), ChallengePhase.ended);
  });

  test('create: title trimmed and cut, bad length falls back, empty refused, cap enforced', () async {
    final db = await openTestDatabase();
    final repo = ChallengeRepository(db);
    final c = await repo.create(userId: 'u1', title: '  ${'ا' * 100}  ', days: 99, today: today);
    expect(c.title.length, kChallengeTitleMax);
    expect(c.days, 14);
    await expectLater(repo.create(userId: 'u1', title: '   ', days: 7, today: today), throwsStateError);
    for (var i = 1; i < kMaxChallenges; i++) {
      await repo.create(userId: 'u1', title: 'c$i', days: 7, today: today);
    }
    await expectLater(repo.create(userId: 'u1', title: 'extra', days: 7, today: today), throwsStateError);
    await repo.create(userId: 'u2', title: 'other user is independent', days: 7, today: today);
  });

  test('toggle: inside the window and not in the future only; isolation', () async {
    final db = await openTestDatabase();
    final repo = ChallengeRepository(db);
    final c = await repo.create(userId: 'u1', title: 'x', days: 7, today: today);
    expect(await repo.toggleDay('u1', c.id, today, today: today), true);
    expect((await repo.byId('u1', c.id))!.checkIns, <String>{'2026-12-15'});
    expect(await repo.toggleDay('u1', c.id, DateTime(2026, 12, 16), today: today), false); // مستقبل
    expect(await repo.toggleDay('u1', c.id, DateTime(2026, 12, 14), today: today), false); // قبل البداية
    expect(await repo.toggleDay('u2', c.id, today, today: today), false); // ليس لها
    expect(await repo.toggleDay('u1', c.id, today, today: today), true); // إلغاء
    expect((await repo.byId('u1', c.id))!.checkIns, isEmpty);
    expect(await repo.all('u2'), isEmpty);
    await repo.delete('u2', c.id);
    expect(await repo.byId('u1', c.id), isNotNull);
    await repo.delete('u1', c.id);
    expect(await repo.byId('u1', c.id), isNull);
  });

  test('no score, streak or percentage wording or code in the challenge feature', () {
    for (final p in <String>['lib/core/models/challenge_models.dart', 'lib/core/repositories/challenge_repository.dart', 'lib/features/challenge/challenge_screen.dart']) {
      final t = File(p).readAsStringSync().toLowerCase();
      for (final bad in <String>['streak', 'score', 'percent', 'package:http', 'share_plus', 'usage_counter', 'assistant_client']) {
        expect(t.contains(bad), false, reason: '$p must not contain $bad');
      }
    }
  });
}
