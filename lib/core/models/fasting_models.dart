/// رمضان وقضاء الصيام: متابعة شخصية هادئة. لا نسب ولا سلاسل أيام ولا مقارنة،
/// ولا أحكام شرعية (الحكم لأهل العلم). التاريخ الهجري تقريبي (جدول أم القرى)
/// وقد يختلف يومًا عن رؤية الهلال في بلدك.
library glowara.models.fasting;

import 'package:hijri/hijri_calendar.dart';

/// fasted: صمتُ يوم من رمضان. missed: لم أصم يومًا من رمضان (يُضاف للقضاء).
/// qada: صمتُ يوم قضاء.
const List<String> kFastKinds = <String>['fasted', 'missed', 'qada'];

const int kOwedBaseMax = 99;

/// ما سُجّل ليوم واحد. المفتاح `<userId>_<YYYY-MM-DD>`.
class FastDay {
  const FastDay({required this.id, required this.userId, required this.day, required this.kind, required this.updatedAt});

  final String id;
  final String userId;
  final String day;
  final String kind;
  final DateTime updatedAt;

  static String idFor(String userId, String day) => '${userId}_$day';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'day': day,
        'kind': kind,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static FastDay? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final day = j['day'];
    final kind = j['kind'];
    if (id is! String || userId is! String || day is! String || kind is! String || !kFastKinds.contains(kind)) return null;
    return FastDay(id: id, userId: userId, day: day, kind: kind, updatedAt: DateTime.tryParse('${j['updatedAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0));
  }
}

/// أيام عليها قضاء من سنوات سابقة (رقم تدخله المستخدمة). المفتاح `<userId>_owed`.
class FastingOwed {
  const FastingOwed({required this.id, required this.userId, required this.base, required this.updatedAt});

  final String id;
  final String userId;
  final int base;
  final DateTime updatedAt;

  static String idFor(String userId) => '${userId}_owed';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'base': base,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static FastingOwed? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final base = j['base'];
    if (id is! String || userId is! String || base is! int) return null;
    return FastingOwed(id: id, userId: userId, base: base.clamp(0, kOwedBaseMax), updatedAt: DateTime.tryParse('${j['updatedAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0));
  }
}

/// المتبقي للقضاء = ما أدخلته من سنوات سابقة + أيام رمضان التي لم أصمها − أيام القضاء التي صمتها.
int qadaRemaining({required int base, required int missed, required int madeUp}) {
  final r = base + missed - madeUp;
  return r < 0 ? 0 : r;
}

class RamadanInfo {
  const RamadanInfo({required this.isRamadan, this.dayOfRamadan, required this.start, required this.daysUntil});

  final bool isRamadan;
  final int? dayOfRamadan;

  /// بداية رمضان الحالي إن كنا فيه، وإلا بداية رمضان القادم (تقريبي).
  final DateTime start;

  /// أيام حتى رمضان القادم (0 إن كنا فيه).
  final int daysUntil;
}

/// يحدّد حالة رمضان من تاريخ اليوم بمسح الأيام بالتقويم الهجري (أم القرى).
RamadanInfo ramadanInfo(DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  final h = HijriCalendar.fromDate(t);
  if (h.hMonth == 9) {
    return RamadanInfo(isRamadan: true, dayOfRamadan: h.hDay, start: t.subtract(Duration(days: h.hDay - 1)), daysUntil: 0);
  }
  var d = t;
  for (var i = 0; i < 420; i++) {
    d = d.add(const Duration(days: 1));
    final x = HijriCalendar.fromDate(d);
    if (x.hMonth == 9 && x.hDay == 1) {
      return RamadanInfo(isRamadan: false, start: d, daysUntil: d.difference(t).inDays);
    }
  }
  return RamadanInfo(isRamadan: false, start: t, daysUntil: 0);
}

/// عدد صفحات المصحف المتداول (مصحف المدينة) 604.
const int kMushafPages = 604;
const List<int> kKhatmaDays = <int>[30, 15, 10, 7];

int khatmaPagesPerDay(int days) => days < 1 ? kMushafPages : (kMushafPages / days).ceil();
