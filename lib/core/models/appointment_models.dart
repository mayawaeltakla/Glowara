/// مواعيدي: مواعيد شخصية بتاريخ ووقت وتذكير محلي اختياري على الجهاز.
/// لا شيء يُرسَل خارج الجهاز. عنوان الموعد قد يظهر في الإشعار على شاشة القفل.
library glowara.models.appointment;

import 'package:glowara/core/models/app_models.dart' show uniqueId;

const int kApptTitleMax = 80;
const int kApptNoteMax = 300;
const int kMaxAppointments = 300;

/// خيارات التذكير: دقائق قبل الموعد (0 = وقت الموعد). null = بلا تذكير.
const List<int> kApptReminderOptions = <int>[0, 15, 60, 1440];

/// عدد التذكيرات القريبة التي تُجدول معًا (حدّ احترازي لعدد الإشعارات المجدولة).
const int kMaxScheduledAppointmentReminders = 40;

class Appointment {
  const Appointment({
    required this.id,
    required this.userId,
    required this.title,
    required this.when,
    this.note = '',
    this.remindMinutes,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final DateTime when;
  final String note;
  final int? remindMinutes;
  final DateTime createdAt;
  final DateTime updatedAt;

  DateTime? get remindAt => remindMinutes == null ? null : when.subtract(Duration(minutes: remindMinutes!));

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'title': title,
        'when': when.toUtc().toIso8601String(),
        'note': note,
        if (remindMinutes != null) 'remindMinutes': remindMinutes,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static Appointment? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final title = j['title'];
    final when = DateTime.tryParse('${j['when']}');
    if (id is! String || userId is! String || title is! String || when == null) return null;
    final r = j['remindMinutes'];
    return Appointment(
      id: id,
      userId: userId,
      title: title,
      when: when.toLocal(),
      note: j['note'] is String ? j['note'] as String : '',
      remindMinutes: r is int && kApptReminderOptions.contains(r) ? r : null,
      createdAt: DateTime.tryParse('${j['createdAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.tryParse('${j['updatedAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static String newId() => uniqueId();
}

/// رقم إشعار ثابت لموعد (FNV-1a على المعرّف، لا `hashCode` لأنه يتغير بين التشغيلات).
/// المدى 1000..90999 بعيد عن أرقام الأذكار والماء (1..300).
int appointmentNotificationId(String appointmentId) {
  var h = 0x811c9dc5;
  for (final unit in appointmentId.codeUnits) {
    h ^= unit;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return 1000 + (h % 90000);
}
