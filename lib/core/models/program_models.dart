/// برامجي: رحلات قصيرة (14 يومًا) بخطوة صغيرة واحدة كل يوم.
/// حضور بلا نقاط: لا نسب ولا سلاسل أيام ولا عقاب. إن فاتك يوم تكملين من حيث وقفتِ.
/// المحتوى مضمَّن في التطبيق (غير ديني وغير طبي)، ولا يقرأ البرنامج أي بيانات أخرى.
library glowara.models.program;

class ProgramDef {
  const ProgramDef({required this.id, required this.title, required this.intro, required this.steps, this.issuer});

  /// بلا شرطة سفلية (يدخل في مفتاح السجل).
  final String id;
  final Map<String, String> title;
  final Map<String, String> intro;
  final List<Map<String, String>> steps;

  /// اسم الجهة التي أصدرت الحزمة المستوردة؛ null للبرامج المضمَّنة.
  final String? issuer;

  bool get imported => issuer != null;

  int get days => steps.length;

  String titleFor(String locale) => title[locale] ?? title['en']!;
  String introFor(String locale) => intro[locale] ?? intro['en']!;
  String stepFor(int day, String locale) => steps[day - 1][locale] ?? steps[day - 1]['en']!;
}

/// حزم المستخدمة المستوردة (تُحمَّل من المستودع قبل عرض البرامج).
List<ProgramDef> importedPrograms = <ProgramDef>[];

ProgramDef? programById(String id) {
  for (final p in <ProgramDef>[...kPrograms, ...importedPrograms]) {
    if (p.id == id) return p;
  }
  return null;
}

/// تقدّم الجلسة في برنامج: الأيام المنجزة (بالترتيب) وآخر يوم تقويمي أُنجزت فيه خطوة.
class ProgramRun {
  const ProgramRun({
    required this.id,
    required this.userId,
    required this.programId,
    required this.startedAt,
    this.doneDays = const <int>[],
    this.lastDoneOn,
    this.finishedAt,
  });

  final String id;
  final String userId;
  final String programId;
  final DateTime startedAt;
  final List<int> doneDays;

  /// `YYYY-MM-DD` أو null.
  final String? lastDoneOn;
  final DateTime? finishedAt;

  static String idFor(String userId, String programId) => '${userId}_$programId';

  bool get finished => finishedAt != null;

  /// أول خطوة لم تُنجز (1..total) أو null إن اكتملت كلها.
  int? nextDay(int total) {
    for (var n = 1; n <= total; n++) {
      if (!doneDays.contains(n)) return n;
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'programId': programId,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'doneDays': doneDays,
        if (lastDoneOn != null) 'lastDoneOn': lastDoneOn,
        if (finishedAt != null) 'finishedAt': finishedAt!.toUtc().toIso8601String(),
      };

  static ProgramRun? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final programId = j['programId'];
    if (id is! String || userId is! String || programId is! String) return null;
    final raw = j['doneDays'];
    final done = raw is List ? (<int>{for (final x in raw) if (x is int && x >= 1 && x <= 99) x}.toList()..sort()) : <int>[];
    final f = j['finishedAt'];
    final l = j['lastDoneOn'];
    return ProgramRun(
      id: id,
      userId: userId,
      programId: programId,
      startedAt: DateTime.tryParse('${j['startedAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
      doneDays: done,
      lastDoneOn: l is String ? l : null,
      finishedAt: f is String ? DateTime.tryParse(f)?.toLocal() : null,
    );
  }
}

Map<String, String> _t(String ar, String en) => <String, String>{'ar': ar, 'en': en};

final List<ProgramDef> kPrograms = <ProgramDef>[
  ProgramDef(
    id: 'reading',
    title: _t('عادة القراءة', 'The reading habit'),
    intro: _t('أربعة عشر يومًا تبنين فيها عادة قراءة صغيرة تبقى. خطوة واحدة كل يوم، وبلا ضغط.', 'Fourteen days to build a small reading habit that lasts. One step a day, no pressure.'),
    steps: <Map<String, String>>[
      _t('اختاري كتابًا يلمس اهتمامك، حتى لو كان صغيرًا.', 'Pick a book that interests you, even a small one.'),
      _t('جهّزي مكانًا مريحًا للقراءة وضعي الكتاب فيه.', 'Set up a comfortable reading spot and put the book there.'),
      _t('اقرئي خمس دقائق فقط اليوم، ولا تزيدي.', 'Read for just five minutes today, no more.'),
      _t('حدّدي وقتًا ثابتًا تقرئين فيه كل يوم.', 'Choose a fixed time of day for reading.'),
      _t('اقرئي عشر دقائق في وقتك الثابت.', 'Read ten minutes at your fixed time.'),
      _t('اكتبي سطرًا واحدًا عمّا قرأتِ.', 'Write one line about what you read.'),
      _t('اقرئي والهاتف بعيد عن يدك.', 'Read with your phone out of reach.'),
      _t('اقرئي عشر دقائق وضعي علامة عند أجمل فكرة.', 'Read ten minutes and mark the best idea.'),
      _t('شاركي فكرة من كتابك مع شخص تحبينه.', 'Share one idea from your book with someone you like.'),
      _t('اقرئي خمس عشرة دقيقة اليوم.', 'Read fifteen minutes today.'),
      _t('انسخي اقتباسًا أعجبك في دفترك.', 'Copy a quote you liked into your notebook.'),
      _t('جرّبي القراءة قبل النوم بدل الشاشة.', 'Try reading before bed instead of a screen.'),
      _t('اقرئي في وقتك الثابت ولاحظي كم صار أسهل.', 'Read at your fixed time and notice how much easier it has become.'),
      _t('اختاري كتابك القادم وكافئي نفسك بشيء لطيف.', 'Choose your next book and treat yourself to something nice.'),
    ],
  ),
  ProgramDef(
    id: 'morning',
    title: _t('روتين الصباح', 'A gentle morning routine'),
    intro: _t('أربعة عشر يومًا لتبني صباحًا هادئًا يناسبك أنتِ، لا صباح شخص آخر.', 'Fourteen days to build a calm morning that fits you, not someone else.'),
    steps: <Map<String, String>>[
      _t('اكتبي كيف تتمنين أن يكون صباحك.', 'Write how you would like your mornings to feel.'),
      _t('حدّدي موعد استيقاظ واقعيًا، لا مثاليًا.', 'Pick a realistic wake-up time, not an ideal one.'),
      _t('جهّزي ما تحتاجينه للصباح من الليلة السابقة.', 'Prepare what you need for the morning the night before.'),
      _t('اشربي كوب ماء أول ما تستيقظين.', 'Drink a glass of water as soon as you wake.'),
      _t('افتحي النافذة أو اخرجي دقيقتين لتستنشقي هواءً نقيًا.', 'Open a window or step outside for two minutes of fresh air.'),
      _t('تحرّكي خمس دقائق: تمدّد أو مشي خفيف.', 'Move for five minutes: stretch or a gentle walk.'),
      _t('تناولي فطورًا بسيطًا وأنتِ جالسة بلا شاشة.', 'Have a simple breakfast sitting down, without a screen.'),
      _t('اكتبي أهم ثلاث مهام لليوم.', 'Write your top three tasks for the day.'),
      _t('ابدئي بأصعب مهمة من الثلاث لعشر دقائق.', 'Start the hardest of the three for ten minutes.'),
      _t('ابتعدي عن الهاتف في أول نصف ساعة بعد الاستيقاظ.', 'Stay off your phone for the first half hour after waking.'),
      _t('أضيفي شيئًا تحبينه إلى صباحك: موسيقى أو قهوة أو قراءة.', 'Add one thing you love to your morning: music, coffee or reading.'),
      _t('راجعي ما نجح وما أتعبك في روتينك.', 'Review what works and what drains you in your routine.'),
      _t('عدّلي خطوة واحدة فقط لتناسبك أكثر.', 'Adjust just one step to suit you better.'),
      _t('اكتبي روتينك النهائي في سطور قليلة واحتفظي به.', 'Write your final routine in a few lines and keep it.'),
    ],
  ),
  ProgramDef(
    id: 'exams',
    title: _t('موسم الامتحانات', 'Exam season'),
    intro: _t('أربعة عشر يومًا لترتيب المذاكرة بهدوء، من الخطة حتى ليلة الامتحان.', 'Fourteen days to organise your studying calmly, from the plan to the night before.'),
    steps: <Map<String, String>>[
      _t('اكتبي مواد الامتحانات وتواريخها.', 'List your exams and their dates.'),
      _t('رتّبي المواد من الأصعب إلى الأسهل.', 'Rank subjects from hardest to easiest.'),
      _t('وزّعي الأيام المتبقية على المواد.', 'Spread the remaining days across your subjects.'),
      _t('جهّزي مكان دراسة هادئًا ومرتبًا.', 'Set up a quiet, tidy study spot.'),
      _t('ادرسي خمسًا وعشرين دقيقة ثم استريحي خمسًا.', 'Study 25 minutes, then rest 5.'),
      _t('لخّصي درسًا واحدًا بكلماتك.', 'Summarize one lesson in your own words.'),
      _t('حلّي أسئلة سابقة لمادة واحدة.', 'Solve past questions for one subject.'),
      _t('نامي مبكرًا الليلة، فالنوم جزء من المذاكرة.', 'Sleep early tonight; sleep is part of studying.'),
      _t('راجعي ملخصك دون النظر إلى الملاحظات.', 'Review your summary without looking at the notes.'),
      _t('اشرحي درسًا بصوت عالٍ كأنك تعلّمين غيرك.', 'Explain a lesson out loud as if you were teaching.'),
      _t('حدّدي ثلاث نقاط ضعف وخصّصي لها وقتًا.', 'Name three weak points and give them time.'),
      _t('جهّزي أدوات الامتحان وطريق الوصول.', 'Prepare your exam supplies and how you will get there.'),
      _t('راجعي الخطوط العريضة فقط ولا تبدئي موضوعًا جديدًا.', 'Review only the outlines; do not start new topics.'),
      _t('تنفّسي بعمق، وثقي أنك فعلتِ ما تستطيعين.', 'Breathe deeply and trust that you have done what you can.'),
    ],
  ),
];
