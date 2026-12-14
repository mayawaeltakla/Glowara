/// دورتي: تسجيل خاص على الجهاز للدورة والأعراض، مع تقدير تقريبي للدورة القادمة،
/// ووضع الحمل (أسبوع الحمل وموعد الولادة التقريبي).
///
/// خصوصية صارمة: هذه البيانات صحية وحسّاسة، فلا تغذّي أي ميزة أخرى (لا الملخص
/// ولا الرؤى ولا الودجت ولا المساعد ولا العدّ ولا المشاركة)، ويحرس ذلك اختبار دائم.
/// التقدير إحصائي بسيط لا يصلح لتحديد الخصوبة ولا لمنع الحمل ولا للتشخيص.
library glowara.models.cycle;

/// أعراض يختارها المستخدمة من قائمة ثابتة (لا نص حر).
const List<String> kCycleSymptoms = <String>[
  'cramps',
  'headache',
  'fatigue',
  'bloating',
  'backache',
  'nausea',
  'tender',
  'acne',
  'lowMood',
  'irritable',
];

const List<String> kCycleFlows = <String>['light', 'medium', 'heavy'];

/// طول دورة معقول لاحتسابه في المتوسط (الأطوال الشاذة تُهمل ولا تُحسب).
const int kCycleMinLength = 15;
const int kCycleMaxLength = 60;

/// ما سجّلته المستخدمة في يوم واحد. المفتاح `<userId>_<YYYY-MM-DD>`.
class CycleDay {
  const CycleDay({
    required this.id,
    required this.userId,
    required this.day,
    this.period = false,
    this.flow,
    this.symptoms = const <String>{},
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String day;
  final bool period;
  final String? flow;
  final Set<String> symptoms;
  final DateTime updatedAt;

  static String idFor(String userId, String day) => '${userId}_$day';

  bool get isBlank => !period && flow == null && symptoms.isEmpty;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'day': day,
        'period': period,
        if (flow != null) 'flow': flow,
        'symptoms': symptoms.toList()..sort(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static CycleDay? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final day = j['day'];
    if (id is! String || userId is! String || day is! String) return null;
    final f = j['flow'];
    final raw = j['symptoms'];
    return CycleDay(
      id: id,
      userId: userId,
      day: day,
      period: j['period'] == true,
      flow: f is String && kCycleFlows.contains(f) ? f : null,
      symptoms: raw is List ? <String>{for (final s in raw) if (s is String && kCycleSymptoms.contains(s)) s} : <String>{},
      updatedAt: DateTime.tryParse('${j['updatedAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

DateTime _d(String key) => DateTime.parse(key);

String _k(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// بداية دورة سُجّلت وطولها (أيام الدم المتصلة).
class CycleStart {
  const CycleStart(this.start, this.periodDays);
  final DateTime start;
  final int periodDays;
}

/// ملخص الدورة. كل التقديرات اختيارية وتظهر فقط حين توجد بيانات كافية.
class CycleSummary {
  const CycleSummary({
    required this.starts,
    required this.lengths,
    this.averageLength,
    this.averagePeriodDays,
    this.nextStart,
    this.marginDays = 0,
    this.cycleDayToday,
  });

  final List<CycleStart> starts;
  final List<int> lengths;
  final int? averageLength;
  final int? averagePeriodDays;
  final DateTime? nextStart;
  final int marginDays;
  final int? cycleDayToday;

  bool get hasEstimate => nextStart != null;
}

/// يحسب الملخص من أيام الدم المسجّلة. التقدير يحتاج بداية ثلاث دورات على الأقل
/// (أي طولين صالحين)، وإلا يُترك فارغًا بدل التخمين.
CycleSummary computeCycleSummary(List<CycleDay> days, DateTime today) {
  final periodDays = days.where((d) => d.period).map((d) => d.day).toSet().toList()..sort();
  final starts = <CycleStart>[];
  var i = 0;
  while (i < periodDays.length) {
    final start = _d(periodDays[i]);
    var run = 1;
    while (i + run < periodDays.length && _d(periodDays[i + run]).difference(start).inDays == run) {
      run++;
    }
    starts.add(CycleStart(start, run));
    i += run;
  }

  final lengths = <int>[];
  for (var s = 1; s < starts.length; s++) {
    final len = starts[s].start.difference(starts[s - 1].start).inDays;
    if (len >= kCycleMinLength && len <= kCycleMaxLength) lengths.add(len);
  }

  final todayOnly = DateTime(today.year, today.month, today.day);
  int? cycleDay;
  if (starts.isNotEmpty) {
    final diff = todayOnly.difference(starts.last.start).inDays;
    if (diff >= 0 && diff < kCycleMaxLength) cycleDay = diff + 1;
  }

  if (lengths.length < 2) {
    return CycleSummary(starts: starts, lengths: lengths, cycleDayToday: cycleDay);
  }
  final recent = lengths.length > 6 ? lengths.sublist(lengths.length - 6) : lengths;
  final avg = (recent.reduce((a, b) => a + b) / recent.length).round();
  final spread = recent.reduce((a, b) => a > b ? a : b) - recent.reduce((a, b) => a < b ? a : b);
  final recentStarts = starts.length > 6 ? starts.sublist(starts.length - 6) : starts;
  final avgPeriod = (recentStarts.map((s) => s.periodDays).reduce((a, b) => a + b) / recentStarts.length).round();
  final margin = spread ~/ 2 < 2 ? 2 : spread ~/ 2;
  return CycleSummary(
    starts: starts,
    lengths: lengths,
    averageLength: avg,
    averagePeriodDays: avgPeriod,
    nextStart: starts.last.start.add(Duration(days: avg)),
    marginDays: margin,
    cycleDayToday: cycleDay,
  );
}

// ---------------------------------------------------------------------------
// الحمل
// ---------------------------------------------------------------------------

/// سجل واحد للمستخدمة: أول يوم من آخر دورة. المفتاح `<userId>_pregnancy`.
class PregnancyRecord {
  const PregnancyRecord({required this.id, required this.userId, required this.lmp, required this.updatedAt});

  final String id;
  final String userId;
  final String lmp;
  final DateTime updatedAt;

  static String idFor(String userId) => '${userId}_pregnancy';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'lmp': lmp,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static PregnancyRecord? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final lmp = j['lmp'];
    if (id is! String || userId is! String || lmp is! String || DateTime.tryParse(lmp) == null) return null;
    return PregnancyRecord(id: id, userId: userId, lmp: lmp, updatedAt: DateTime.tryParse('${j['updatedAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0));
  }
}

class PregnancyInfo {
  const PregnancyInfo({required this.weeks, required this.days, required this.trimester, required this.dueDate, required this.daysLeft});

  final int weeks;
  final int days;
  final int trimester;
  final DateTime dueDate;
  final int daysLeft;
}

/// أسبوع الحمل وموعد الولادة التقريبي (قاعدة نيجيل: أول يوم من آخر دورة + 280 يومًا).
/// يرجع null إن كان التاريخ في المستقبل أو بعيدًا جدًا (أكثر من 300 يوم)، ليطلب التطبيق
/// مراجعة التاريخ بدل عرض رقم غير منطقي.
PregnancyInfo? computePregnancy(String lmp, DateTime today) {
  final start = DateTime.tryParse(lmp);
  if (start == null) return null;
  final t = DateTime(today.year, today.month, today.day);
  final elapsed = t.difference(DateTime(start.year, start.month, start.day)).inDays;
  if (elapsed < 0 || elapsed > 300) return null;
  final due = DateTime(start.year, start.month, start.day).add(const Duration(days: 280));
  final weeks = elapsed ~/ 7;
  return PregnancyInfo(
    weeks: weeks,
    days: elapsed % 7,
    trimester: weeks < 14 ? 1 : (weeks < 28 ? 2 : 3),
    dueDate: due,
    daysLeft: due.difference(t).inDays,
  );
}

String cycleDateKey(DateTime d) => _k(d);
