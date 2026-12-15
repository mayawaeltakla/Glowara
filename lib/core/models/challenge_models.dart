/// تحدٍّ لطيف: شيء تختارينه لنفسك (قراءة، مشي، ماء...) لمدة 7 أو 14 أو 21 أو 30 يومًا.
/// حضور بلا نقاط: لا نسب ولا سلاسل أيام ولا مقارنة، ولا شيء يُكسر إن فاتك يوم.
library glowara.models.challenge;

import 'package:glowara/core/models/app_models.dart' show uniqueId;

const List<int> kChallengeLengths = <int>[7, 14, 21, 30];
const int kChallengeTitleMax = 60;
const int kMaxChallenges = 10;

final RegExp _dayKey = RegExp(r'^\d{4}-\d{2}-\d{2}$');

String challengeDayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

enum ChallengePhase { active, ended }

class Challenge {
  const Challenge({
    required this.id,
    required this.userId,
    required this.title,
    required this.days,
    required this.start,
    this.checkIns = const <String>{},
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String title;
  final int days;

  /// أول يوم `YYYY-MM-DD`.
  final String start;
  final Set<String> checkIns;
  final DateTime createdAt;

  DateTime get startDate => DateTime.parse(start);
  DateTime dateOf(int n) => DateTime(startDate.year, startDate.month, startDate.day + n - 1);
  DateTime get endDate => dateOf(days);

  /// رقم اليوم (1..days) أو null إن كان خارج النافذة.
  int? dayNumber(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    final diff = t.difference(DateTime(startDate.year, startDate.month, startDate.day)).inDays;
    return diff >= 0 && diff < days ? diff + 1 : null;
  }

  ChallengePhase phase(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    return t.isAfter(endDate) ? ChallengePhase.ended : ChallengePhase.active;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'title': title,
        'days': days,
        'start': start,
        'checkIns': checkIns.toList()..sort(),
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  static Challenge? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final title = j['title'];
    final days = j['days'];
    final start = j['start'];
    if (id is! String || userId is! String || title is! String || days is! int || start is! String || !_dayKey.hasMatch(start)) return null;
    if (!kChallengeLengths.contains(days)) return null;
    final raw = j['checkIns'];
    return Challenge(
      id: id,
      userId: userId,
      title: title,
      days: days,
      start: start,
      checkIns: raw is List ? <String>{for (final x in raw) if (x is String && _dayKey.hasMatch(x)) x} : <String>{},
      createdAt: DateTime.tryParse('${j['createdAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static String newId() => uniqueId();
}
