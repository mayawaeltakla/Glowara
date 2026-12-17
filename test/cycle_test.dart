import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/models/cycle_models.dart';
import 'package:glowara/core/repositories/cycle_repository.dart';

import 'support/test_db.dart';

CycleDay _p(String day) => CycleDay(id: 'u_$day', userId: 'u', day: day, period: true, updatedAt: DateTime(2026));

List<CycleDay> _cycles(List<String> starts, {int len = 5}) {
  final out = <CycleDay>[];
  for (final s in starts) {
    final d = DateTime.parse(s);
    for (var i = 0; i < len; i++) {
      out.add(_p(cycleDateKey(d.add(Duration(days: i)))));
    }
  }
  return out;
}

void main() {
  final today = DateTime(2026, 12, 14);

  test('no estimate with fewer than three cycle starts', () {
    expect(computeCycleSummary(const <CycleDay>[], today).hasEstimate, false);
    final two = computeCycleSummary(_cycles(<String>['2026-10-27', '2026-11-25']), today);
    expect(two.starts.length, 2);
    expect(two.hasEstimate, false);
    expect(two.nextStart, isNull);
  });

  test('estimate from three starts: average, range margin, cycle day', () {
    final s = computeCycleSummary(_cycles(<String>['2026-09-01', '2026-09-29', '2026-10-27', '2026-11-25']), today);
    expect(s.lengths, <int>[28, 28, 29]);
    expect(s.averageLength, 28);
    expect(s.averagePeriodDays, 5);
    expect(s.nextStart, DateTime(2026, 12, 23));
    expect(s.marginDays, 2);
    expect(s.cycleDayToday, 20);
  });

  test('absurd gaps are ignored, not averaged', () {
    final s = computeCycleSummary(_cycles(<String>['2026-01-01', '2026-01-08', '2026-06-01', '2026-06-29', '2026-07-27']), today);
    // 7 days and 144 days are dropped; 28 and 28 remain.
    expect(s.lengths, <int>[28, 28]);
    expect(s.averageLength, 28);
  });

  test('pregnancy math: weeks, trimester, due date, invalid dates', () {
    final p = computePregnancy('2026-09-07', today)!;
    expect(p.weeks, 14);
    expect(p.days, 0);
    expect(p.trimester, 2);
    expect(p.dueDate, DateTime(2026, 9, 7).add(const Duration(days: 280)));
    expect(p.daysLeft, 182);
    expect(computePregnancy('2026-12-20', today), isNull);
    expect(computePregnancy('2025-01-01', today), isNull);
    expect(computePregnancy('not-a-date', today), isNull);
    expect(computePregnancy('2026-12-01', today)!.trimester, 1);
    expect(computePregnancy('2026-06-01', today)!.trimester, 3);
  });

  test('repository: save, blank deletes, flow only with period, isolation', () async {
    final db = await openTestDatabase();
    final repo = CycleRepository(db);
    final day = DateTime(2026, 12, 14);
    await repo.setDay(userId: 'u1', day: day, period: false, flow: 'heavy', symptoms: <String>{'cramps', 'bogus'});
    var d = (await repo.forDay('u1', day))!;
    expect(d.flow, isNull);
    expect(d.symptoms, <String>{'cramps'});
    await repo.setDay(userId: 'u1', day: day, period: true, flow: 'heavy', symptoms: <String>{'cramps'});
    d = (await repo.forDay('u1', day))!;
    expect(d.flow, 'heavy');
    expect(await repo.forDay('u2', day), isNull);
    expect(await repo.all('u2'), isEmpty);
    await repo.setDay(userId: 'u1', day: day, period: false);
    expect(await repo.forDay('u1', day), isNull);
    expect(await db.count('cycleDays'), 0);
  });

  test('repository: pregnancy record per user, can be cleared', () async {
    final db = await openTestDatabase();
    final repo = CycleRepository(db);
    await repo.setPregnancy('u1', DateTime(2026, 9, 7));
    expect((await repo.pregnancy('u1'))!.lmp, '2026-09-07');
    expect(await repo.pregnancy('u2'), isNull);
    await repo.setPregnancy('u1', DateTime(2026, 9, 10));
    expect(await db.count('pregnancy'), 1);
    await repo.clearPregnancy('u1');
    expect(await repo.pregnancy('u1'), isNull);
  });
}
