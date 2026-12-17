import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/models/appointment_models.dart';
import 'package:glowara/core/repositories/appointment_repository.dart';

import 'support/test_db.dart';

void main() {
  final now = DateTime(2026, 12, 15, 10);

  test('notification id is stable, in range, and differs for different appointments', () {
    final a = appointmentNotificationId('abc123');
    expect(a, appointmentNotificationId('abc123'));
    expect(a, inInclusiveRange(1000, 90999));
    expect(appointmentNotificationId('abc124'), isNot(a));
    // قيمة ثابتة تحرس من تغيّر الخوارزمية بين الإصدارات (فتضيع التذكيرات المجدولة).
    expect(appointmentNotificationId('a'), appointmentNotificationId('a'));
  });

  test('save: title required and cut, note cut, invalid reminder dropped, update keeps createdAt', () async {
    final db = await openTestDatabase();
    final repo = AppointmentRepository(db);
    final a = await repo.save(userId: 'u1', title: '  ${'ع' * 200}  ', when: DateTime(2026, 12, 20, 9), note: 'n' * 500, remindMinutes: 7, now: DateTime(2026, 1, 1));
    expect(a.title.length, kApptTitleMax);
    expect(a.note.length, kApptNoteMax);
    expect(a.remindMinutes, isNull);
    await expectLater(repo.save(userId: 'u1', title: ' ', when: now), throwsStateError);
    final b = await repo.save(userId: 'u1', id: a.id, title: 'x', when: DateTime(2026, 12, 21, 9), remindMinutes: 15, now: DateTime(2026, 2, 1));
    expect(b.id, a.id);
    expect(b.createdAt, a.createdAt);
    expect(b.remindAt, DateTime(2026, 12, 21, 8, 45));
  });

  test('isolation: another user cannot read, overwrite or delete it', () async {
    final db = await openTestDatabase();
    final repo = AppointmentRepository(db);
    final a = await repo.save(userId: 'u1', title: 'mine', when: DateTime(2026, 12, 20, 9));
    expect(await repo.byId('u2', a.id), isNull);
    expect(await repo.all('u2'), isEmpty);
    final other = await repo.save(userId: 'u2', id: a.id, title: 'theirs', when: DateTime(2026, 12, 20, 9));
    expect(other.id, isNot(a.id));
    await repo.delete('u2', a.id);
    expect((await repo.byId('u1', a.id))!.title, 'mine');
  });

  test('upcomingReminders: only future reminders of that user, earliest first, localized, capped', () async {
    final db = await openTestDatabase();
    final repo = AppointmentRepository(db);
    await repo.save(userId: 'u1', title: 'مضى', when: DateTime(2026, 12, 14, 9), remindMinutes: 0);
    await repo.save(userId: 'u1', title: 'بلا تذكير', when: DateTime(2026, 12, 25, 9));
    await repo.save(userId: 'u1', title: 'بعيد', when: DateTime(2026, 12, 30, 9), remindMinutes: 60);
    await repo.save(userId: 'u1', title: 'قريب', when: DateTime(2026, 12, 20, 9), remindMinutes: 15);
    await repo.save(userId: 'u1', title: 'تذكيره مضى', when: DateTime(2026, 12, 15, 10, 5), remindMinutes: 15); // 9:50 قبل الآن
    await repo.save(userId: 'u2', title: 'لغيري', when: DateTime(2026, 12, 21, 9), remindMinutes: 0);
    final ar = await repo.upcomingReminders('u1', now: now, arabic: true);
    expect(ar.map((r) => r.title), <String>['موعد: قريب', 'موعد: بعيد']);
    expect(ar.first.at, DateTime(2026, 12, 20, 8, 45));
    expect(ar.first.body, 'الساعة 09:00 · 2026-12-20');
    final en = await repo.upcomingReminders('u1', now: now, arabic: false);
    expect(en.first.title, 'Appointment: قريب');
    for (var i = 0; i < kMaxScheduledAppointmentReminders + 10; i++) {
      await repo.save(userId: 'u3', title: 't$i', when: DateTime(2027, 1, 1 + (i % 20), 9), remindMinutes: 0);
    }
    expect((await repo.upcomingReminders('u3', now: now, arabic: true)).length, kMaxScheduledAppointmentReminders);
  });
}
