/// لحظة غلوارا: طقس يومي قصير (صباحًا نيّة، مساءً شكر) يُختم ببطاقة جميلة قابلة
/// للمشاركة. بلا أرقام ولا سلاسل أيام ولا مقارنة. كل الأسئلة والعبارات هنا كتابة
/// غلوارا نفسها وليست نصوصًا دينية.
library glowara.models.moment;

const List<String> kMomentKinds = <String>['morning', 'evening'];
const int kMomentLineMax = 140;

/// ما كتبته المستخدمة في يوم واحد. المفتاح `<userId>_<YYYY-MM-DD>`.
class MomentDay {
  const MomentDay({
    required this.id,
    required this.userId,
    required this.day,
    this.morning,
    this.evening,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String day;
  final String? morning;
  final String? evening;
  final DateTime updatedAt;

  static String idFor(String userId, String day) => '${userId}_$day';

  String? line(String kind) => kind == 'morning' ? morning : evening;

  bool get isBlank => (morning ?? '').isEmpty && (evening ?? '').isEmpty;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'day': day,
        if (morning != null) 'morning': morning,
        if (evening != null) 'evening': evening,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static MomentDay? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final day = j['day'];
    if (id is! String || userId is! String || day is! String) return null;
    String? clean(Object? v) {
      if (v is! String) return null;
      final t = v.trim();
      if (t.isEmpty) return null;
      return t.length > kMomentLineMax ? t.substring(0, kMomentLineMax) : t;
    }

    return MomentDay(
      id: id,
      userId: userId,
      day: day,
      morning: clean(j['morning']),
      evening: clean(j['evening']),
      updatedAt: DateTime.tryParse('${j['updatedAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

const Map<String, Map<String, List<String>>> _prompts = <String, Map<String, List<String>>>{
  'ar': <String, List<String>>{
    'morning': <String>[
      'ما الشيء الصغير الذي ستفعلينه اليوم لأجل نفسك؟',
      'ما النيّة التي تريدين أن ترافقك اليوم؟',
      'إن كان يومك سيمرّ بهدوء، فما الذي يجعله كذلك؟',
      'ما أمر واحد يكفيك اليوم لتشعري بأنك أنجزتِ؟',
      'كيف تريدين أن تشعري في آخر هذا اليوم؟',
      'ما الذي تحتاجينه اليوم أكثر من غيره؟',
      'ما الذي ستمنحينه اليوم كامل انتباهك؟',
      'أي لطف تودّين أن تقدّميه لنفسك اليوم؟',
    ],
    'evening': <String>[
      'ما الذي تشكرين عليه من هذا اليوم؟',
      'ما أجمل لحظة مرّت بك اليوم؟',
      'من أسعدك اليوم أو ساعدك؟',
      'ما الشيء الصغير الذي سار جيدًا اليوم؟',
      'ما الذي تعلّمتِه عن نفسك اليوم؟',
      'ما الذي تريدين أن تتركيه خلفك الليلة؟',
      'ما الذي تتطلعين إليه غدًا؟',
      'ما أمر هادئ جميل لاحظتِه اليوم؟',
    ],
  },
  'en': <String, List<String>>{
    'morning': <String>[
      'What small thing will you do for yourself today?',
      'What intention would you like to carry with you today?',
      'If today were to pass gently, what would make it so?',
      'What one thing would be enough to feel you did well today?',
      'How would you like to feel at the end of today?',
      'What do you need most today?',
      'What will you give your full attention to today?',
      'What kindness would you like to offer yourself today?',
    ],
    'evening': <String>[
      'What are you grateful for from today?',
      'What was the loveliest moment of your day?',
      'Who made you happy or helped you today?',
      'What small thing went well today?',
      'What did you learn about yourself today?',
      'What would you like to leave behind tonight?',
      'What are you looking forward to tomorrow?',
      'What quiet, lovely thing did you notice today?',
    ],
  },
};

const Map<String, Map<String, List<String>>> _suggestions = <String, Map<String, List<String>>>{
  'ar': <String, List<String>>{
    'morning': <String>['أن أكون لطيفة مع نفسي', 'أن أبدأ بأصعب مهمة', 'أن آخذ استراحة بلا ذنب', 'أن أنتبه لما أفعله'],
    'evening': <String>['صحتي', 'من أحبّهم', 'هدوء هذا المساء', 'شيء تعلّمته'],
  },
  'en': <String, List<String>>{
    'morning': <String>['To be kind to myself', 'To start with the hardest task', 'To rest without guilt', 'To be present in what I do'],
    'evening': <String>['My health', 'The people I love', 'This quiet evening', 'Something I learned'],
  },
};

const Map<String, List<String>> _phrases = <String, List<String>>{
  'ar': <String>[
    'خطوة صغيرة تكفي.',
    'أنتِ تفعلين ما بوسعك.',
    'اليوم يكفيك كما هو.',
    'لا يلزمك أن تكوني مثاليّة.',
    'الهدوء إنجاز أيضًا.',
    'ما يهمّ هو حضورك.',
  ],
  'en': <String>[
    'One small step is enough.',
    'You are doing what you can.',
    'Today is enough as it is.',
    'You do not have to be perfect.',
    'Calm is an achievement too.',
    'What matters is that you are here.',
  ],
};

String _lang(String locale) => locale == 'ar' ? 'ar' : 'en';

/// يوم السنة لاختيار عنصر ثابت طوال اليوم (يتغيّر من يوم لآخر).
int _dayIndex(DateTime d) => DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(d.year, 1, 1)).inDays;

String momentPrompt(String kind, String locale, DateTime day) {
  final list = _prompts[_lang(locale)]![kind == 'morning' ? 'morning' : 'evening']!;
  return list[_dayIndex(day) % list.length];
}

List<String> momentSuggestions(String kind, String locale) =>
    _suggestions[_lang(locale)]![kind == 'morning' ? 'morning' : 'evening']!;

String momentPhrase(String locale, DateTime day) {
  final list = _phrases[_lang(locale)]!;
  return list[(_dayIndex(day) + 3) % list.length];
}

/// الصباح قبل الثالثة عصرًا، وبعدها المساء.
String defaultMomentKind(DateTime now) => now.hour < 15 ? 'morning' : 'evening';
