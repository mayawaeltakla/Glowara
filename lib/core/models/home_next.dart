/// «التالي لك» في الرئيسية: ما ينتظر المستخدمة قريبًا من خطة حياتها.
///
/// المصادر الوحيدة: المواعيد والبرامج الجارية والتحدّيات، والصلاة القادمة إن فعّلتها المستخدمة. لا تُقرأ هنا أي بيانات خاصة (الدورة،
/// المزاج، المذكرات، العبادات). لا درجات ولا نسب ولا سلاسل: عنوان ووقت فقط.
library glowara.models.home_next;

import 'package:glowara/core/models/appointment_models.dart';
import 'package:glowara/core/models/challenge_models.dart';
import 'package:glowara/core/models/program_models.dart';
import 'package:glowara/core/utils/date_utils.dart';

enum NextKind { appointment, program, challenge, prayer }

class NextItem {
  const NextItem({
    required this.kind,
    required this.title,
    required this.route,
    this.when,
  });

  final NextKind kind;
  final String title;

  /// وجهة الفتح (مسار موجود أصلًا).
  final String route;

  /// وقت الموعد (للمواعيد فقط).
  final DateTime? when;
}

/// أقصى عدد عناصر في البطاقة.
const int kNextMax = 3;

/// أبعد موعد يُعرض (أيام من الآن).
const int kNextAppointmentDays = 14;

/// يبني قائمة «التالي لك»: أقرب المواعيد القادمة، ثم البرامج والتحدّيات الجارية
/// التي لم تُنجز خطوتها/علامتها اليوم. [programTitle] يعيد عنوان البرنامج أو null إن لم يُعرف.
List<NextItem> buildNextItems({
  required List<Appointment> appointments,
  required List<Challenge> challenges,
  required DateTime now,
  List<ProgramRun> programs = const <ProgramRun>[],
  String? Function(String programId)? programTitle,
  NextItem? prayer,
  int max = kNextMax,
}) {
  final horizon = now.add(const Duration(days: kNextAppointmentDays));
  final upcoming = appointments
      .where((a) => !a.when.isBefore(now) && !a.when.isAfter(horizon))
      .toList()
    ..sort((a, b) => a.when.compareTo(b.when));

  final today = dateKey(now);
  final pending = challenges
      .where((c) => c.phase(now) == ChallengePhase.active && c.dayNumber(now) != null && !c.checkIns.contains(today))
      .toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  final runs = programs
      .where((r) => !r.finished && r.lastDoneOn != today && programTitle?.call(r.programId) != null)
      .toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  final items = <NextItem>[
    if (prayer != null) prayer,
    for (final a in upcoming.take(2))
      NextItem(kind: NextKind.appointment, title: a.title, route: '/appointments', when: a.when),
    for (final r in runs)
      NextItem(kind: NextKind.program, title: programTitle!(r.programId)!, route: '/programs'),
    for (final c in pending) NextItem(kind: NextKind.challenge, title: c.title, route: '/challenges'),
  ];
  return items.take(max).toList();
}
