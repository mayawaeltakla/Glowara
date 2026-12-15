import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/models/year_review_models.dart';

void main() {
  test('keeps only the requested year, sorted by date', () {
    final r = buildYearReview(
      year: 2026,
      achievedDreams: <YearItem>[YearItem('b', DateTime(2026, 8, 1)), YearItem('a', DateTime(2026, 2, 1)), YearItem('old', DateTime(2025, 12, 31))],
      finishedBooks: <YearItem>[YearItem('next', DateTime(2027, 1, 1))],
      earnedMilestones: <MapEntry<String, DateTime>>[MapEntry('m2', DateTime(2026, 9, 1)), MapEntry('m1', DateTime(2026, 1, 1))],
    );
    expect(r.dreams.map((i) => i.title), <String>['a', 'b']);
    expect(r.books, isEmpty);
    expect(r.milestoneIds, <String>['m1', 'm2']);
    expect(r.isEmpty, false);
  });

  test('empty when nothing happened', () {
    final r = buildYearReview(year: 2026, achievedDreams: const <YearItem>[], finishedBooks: const <YearItem>[], earnedMilestones: const <MapEntry<String, DateTime>>[]);
    expect(r.isEmpty, true);
  });
}
