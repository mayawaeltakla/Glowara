/// مراجعة السنة: قصة هادئة مبنية على ما حقّقتِه فعلًا في السنة (أحلام تحققت، كتب
/// أُنهيت، إنجازات). بلا نقاط ولا نسب ولا مقارنة بسنة أخرى أو بشخص آخر.
/// لا تقرأ المذكرات ولا المزاج ولا الدورة ولا ركني الخاص.
library glowara.models.year_review;

class YearItem {
  const YearItem(this.title, this.date);
  final String title;
  final DateTime date;
}

class YearReview {
  const YearReview({required this.year, required this.dreams, required this.books, required this.milestoneIds});

  final int year;
  final List<YearItem> dreams;
  final List<YearItem> books;
  final List<String> milestoneIds;

  bool get isEmpty => dreams.isEmpty && books.isEmpty && milestoneIds.isEmpty;
}

/// يجمع ما حدث في [year] من القوائم المعطاة (يحتفظ فقط بما تاريخه في السنة).
YearReview buildYearReview({
  required int year,
  required Iterable<YearItem> achievedDreams,
  required Iterable<YearItem> finishedBooks,
  required Iterable<MapEntry<String, DateTime>> earnedMilestones,
}) {
  List<YearItem> pick(Iterable<YearItem> src) => (src.where((i) => i.date.year == year).toList()..sort((a, b) => a.date.compareTo(b.date)));
  final ms = earnedMilestones.where((e) => e.value.year == year).toList()..sort((a, b) => a.value.compareTo(b.value));
  return YearReview(
    year: year,
    dreams: pick(achievedDreams),
    books: pick(finishedBooks),
    milestoneIds: ms.map((e) => e.key).toList(),
  );
}
