/// مستودع المواعيد. يكتب `appointments` وحدها. يعطي المجدول قائمة التذكيرات القادمة.
library glowara.repositories.appointment;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/appointment_models.dart';
import 'package:glowara/core/services/reminder_types.dart';

class AppointmentRepository {
  AppointmentRepository(this._db);

  final LocalDatabase _db;

  static const String _store = 'appointments';

  Future<List<Appointment>> all(String userId) async {
    final list = await _db.list(_store, Appointment.fromJson, filter: Filter.equals('userId', userId));
    return list.whereType<Appointment>().toList()..sort((a, b) => a.when.compareTo(b.when));
  }

  Future<Appointment?> byId(String userId, String id) async {
    final a = await _db.byId(_store, id, Appointment.fromJson);
    return a != null && a.userId == userId ? a : null;
  }

  /// يحفظ موعدًا (جديدًا إن كان [id] فارغًا). العنوان مطلوب.
  Future<Appointment> save({
    required String userId,
    String? id,
    required String title,
    required DateTime when,
    String note = '',
    int? remindMinutes,
    DateTime? now,
  }) async {
    var t = title.trim();
    if (t.isEmpty) throw StateError('empty title');
    if (t.length > kApptTitleMax) t = t.substring(0, kApptTitleMax);
    var n = note.trim();
    if (n.length > kApptNoteMax) n = n.substring(0, kApptNoteMax);
    final stamp = now ?? DateTime.now();
    final existing = id == null ? null : await byId(userId, id);
    if (existing == null && (await all(userId)).length >= kMaxAppointments) throw StateError('too many appointments');
    final a = Appointment(
      id: existing?.id ?? Appointment.newId(),
      userId: userId,
      title: t,
      when: when,
      note: n,
      remindMinutes: remindMinutes != null && kApptReminderOptions.contains(remindMinutes) ? remindMinutes : null,
      createdAt: existing?.createdAt ?? stamp,
      updatedAt: stamp,
    );
    await _db.put(_store, a.id, a.toJson());
    return a;
  }

  Future<void> delete(String userId, String id) async {
    if (await byId(userId, id) != null) await _db.delete(_store, id);
  }

  /// التذكيرات التي لم يحن وقتها بعد (الأقرب أولًا، بحدّ أقصى).
  Future<List<OneOffReminder>> upcomingReminders(String userId, {required DateTime now, required bool arabic}) async {
    final out = <OneOffReminder>[];
    for (final a in await all(userId)) {
      final at = a.remindAt;
      if (at == null || !at.isAfter(now)) continue;
      out.add(OneOffReminder(
        id: appointmentNotificationId(a.id),
        at: at,
        title: arabic ? 'موعد: ${a.title}' : 'Appointment: ${a.title}',
        body: _body(a, arabic),
      ));
    }
    out.sort((x, y) => x.at.compareTo(y.at));
    return out.take(kMaxScheduledAppointmentReminders).toList();
  }

  String _body(Appointment a, bool arabic) {
    final h = a.when.hour.toString().padLeft(2, '0');
    final m = a.when.minute.toString().padLeft(2, '0');
    final d = '${a.when.year}-${a.when.month.toString().padLeft(2, '0')}-${a.when.day.toString().padLeft(2, '0')}';
    return arabic ? 'الساعة $h:$m · $d' : 'At $h:$m · $d';
  }
}
