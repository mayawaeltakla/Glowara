import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/models/fasting_models.dart';
import 'package:glowara/core/repositories/fasting_repository.dart';

import 'support/test_db.dart';

void main() {
  test('ramadanInfo is consistent across the month and before it', () {
    final start = ramadanInfo(DateTime(2026, 12, 15)).start;
    expect(ramadanInfo(DateTime(2026, 12, 15)).isRamadan, false);
    expect(ramadanInfo(DateTime(2026, 12, 15)).daysUntil, start.difference(DateTime(2026, 12, 15)).inDays);
    final first = ramadanInfo(start);
    expect(first.isRamadan, true);
    expect(first.dayOfRamadan, 1);
    final fifth = ramadanInfo(start.add(const Duration(days: 4)));
    expect(fifth.dayOfRamadan, 5);
    expect(fifth.start, start);
    final before = ramadanInfo(start.subtract(const Duration(days: 10)));
    expect(before.isRamadan, false);
    expect(before.daysUntil, 10);
    // رمضان 29 أو 30 يومًا: اليوم التالي له ليس رمضان.
    final lastDay = start.add(const Duration(days: 29));
    expect(ramadanInfo(lastDay.add(const Duration(days: 1))).isRamadan, false);
  });

  test('qadaRemaining never goes below zero', () {
    expect(qadaRemaining(base: 3, missed: 2, madeUp: 1), 4);
    expect(qadaRemaining(base: 0, missed: 0, madeUp: 5), 0);
  });

  test('khatma pages per day', () {
    expect(khatmaPagesPerDay(30), 21);
    expect(khatmaPagesPerDay(15), 41);
    expect(khatmaPagesPerDay(7), 87);
    expect(khatmaPagesPerDay(0), kMushafPages);
  });

  test('repository: one kind per day, clearing, isolation, base clamp, remaining', () async {
    final db = await openTestDatabase();
    final repo = FastingRepository(db);
    final d1 = DateTime(2027, 2, 10);
    final d2 = DateTime(2027, 3, 20);
    await repo.setDay('u1', d1, 'missed');
    await repo.setDay('u1', d1, 'fasted');
    expect((await repo.forDay('u1', d1))!.kind, 'fasted');
    expect(await db.count('fastDays'), 1);
    await repo.setDay('u1', d1, 'missed');
    await repo.setBase('u1', 2);
    expect(await repo.remaining('u1'), 3);
    await repo.setDay('u1', d2, 'qada');
    expect(await repo.remaining('u1'), 2);
    expect(await repo.remaining('u2'), 0);
    expect(await repo.forDay('u2', d1), isNull);
    await repo.setBase('u1', 5000);
    expect(await repo.base('u1'), kOwedBaseMax);
    await repo.setBase('u1', -4);
    expect(await repo.base('u1'), 0);
    await repo.setDay('u1', d1, null);
    expect(await repo.forDay('u1', d1), isNull);
    expect(() => repo.setDay('u1', d1, 'bogus'), throwsArgumentError);
  });
}
