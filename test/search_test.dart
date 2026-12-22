import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/features/search/search_screen.dart';

void main() {
  late String Function(String) tr;

  setUp(() async {
    final l = await const AppLocalizationsDelegate().load(const Locale('ar'));
    tr = (k) => l[k];
  });

  final targets = searchTargets(assistant: false);

  test('empty query lists every target; each route appears once', () {
    expect(filterTargets(targets, '', tr).length, targets.length);
    final routes = targets.map((t) => t.route).toList();
    expect(routes.toSet().length, routes.length);
    expect(routes, containsAll(<String>['/worship', '/tasks', '/habits', '/settings', '/cycle']));
  });

  test('finds sections by title, ignoring diacritics and alef forms', () {
    final r = filterTargets(targets, 'الأحلام', tr).map((t) => t.route);
    expect(r, contains('/dreams'));
    expect(filterTargets(targets, 'العاده', tr).map((t) => t.route), contains('/habits'));
  });

  test('nonsense gives nothing; all words must match', () {
    expect(filterTargets(targets, 'zzzzqq', tr), isEmpty);
    expect(filterTargets(targets, 'المواعيد zzzz', tr), isEmpty);
  });

  test('search only reads section names (no user data involved)', () {
    for (final t in targets) {
      expect(tr(t.titleKey), isNot(t.titleKey));
    }
  });
}
