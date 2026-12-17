import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/moment_models.dart';
import 'package:glowara/core/repositories/moment_repository.dart';

import 'support/test_db.dart';

void main() {
  group('prompts and phrases', () {
    test('stable within a day, vary across days, in both languages', () {
      final d = DateTime(2026, 12, 14);
      expect(momentPrompt('morning', 'ar', d), momentPrompt('morning', 'ar', DateTime(2026, 12, 14, 20)));
      expect(momentPrompt('morning', 'ar', d), isNot(momentPrompt('morning', 'ar', DateTime(2026, 12, 15))));
      expect(momentPrompt('evening', 'en', d), isNot(momentPrompt('evening', 'ar', d)));
      final seen = <String>{for (var i = 0; i < 8; i++) momentPrompt('evening', 'ar', DateTime(2026, 3, 1 + i))};
      expect(seen.length, 8);
      expect(momentPhrase('ar', d), isNotEmpty);
      expect(momentSuggestions('morning', 'ar'), hasLength(4));
      expect(momentSuggestions('evening', 'fr'), momentSuggestions('evening', 'en'), reason: 'unknown locale falls back to English');
    });

    test('no numbers, scores or streaks in any prompt, suggestion or phrase', () {
      final digits = RegExp(r'[0-9٠-٩]');
      final words = RegExp(r'(streak|score|points|نقاط|سلسلة|درجة)', caseSensitive: false);
      for (final l in <String>['ar', 'en']) {
        for (final k in kMomentKinds) {
          for (var i = 0; i < 20; i++) {
            final t = '${momentPrompt(k, l, DateTime(2026, 1, 1 + i))} ${momentPhrase(l, DateTime(2026, 1, 1 + i))} ${momentSuggestions(k, l).join(' ')}';
            expect(digits.hasMatch(t), isFalse, reason: t);
            expect(words.hasMatch(t), isFalse, reason: t);
          }
        }
      }
    });

    test('default kind switches at 15:00', () {
      expect(defaultMomentKind(DateTime(2026, 1, 1, 6)), 'morning');
      expect(defaultMomentKind(DateTime(2026, 1, 1, 14, 59)), 'morning');
      expect(defaultMomentKind(DateTime(2026, 1, 1, 15)), 'evening');
      expect(defaultMomentKind(DateTime(2026, 1, 1, 23)), 'evening');
    });

    test('a damaged record parses tolerantly', () {
      expect(MomentDay.fromJson(<String, dynamic>{'id': 1}), isNull);
      final m = MomentDay.fromJson(<String, dynamic>{'id': 'a_b', 'userId': 'a', 'day': '2026-12-14', 'morning': '  ', 'evening': 'x' * 500})!;
      expect(m.morning, isNull);
      expect(m.evening!.length, kMomentLineMax);
    });
  });

  group('repository', () {
    late LocalDatabase db;
    late MomentRepository repo;
    final day = DateTime(2026, 12, 14);

    setUp(() async {
      db = await openTestDatabase();
      repo = MomentRepository(db);
    });

    test('morning and evening lines are independent and clearing removes the record', () async {
      await repo.setLine(userId: 'u1', day: day, kind: 'morning', text: ' نيتي ');
      var m = await repo.forDay('u1', day);
      expect(m!.morning, 'نيتي');
      expect(m.evening, isNull);
      await repo.setLine(userId: 'u1', day: day, kind: 'evening', text: 'شكري');
      m = await repo.forDay('u1', day);
      expect(m!.morning, 'نيتي');
      expect(m.evening, 'شكري');
      await repo.setLine(userId: 'u1', day: day, kind: 'morning', text: '');
      await repo.setLine(userId: 'u1', day: day, kind: 'evening', text: '   ');
      expect(await repo.forDay('u1', day), isNull);
      expect(await db.count('moments'), 0);
    });

    test('lines are capped and an unknown kind is rejected', () async {
      final m = await repo.setLine(userId: 'u1', day: day, kind: 'morning', text: 'x' * 400);
      expect(m!.morning!.length, kMomentLineMax);
      expect(() => repo.setLine(userId: 'u1', day: day, kind: 'noon', text: 'x'), throwsArgumentError);
    });

    test('another account never sees my lines, in lookups, recents or backups', () async {
      await repo.setLine(userId: 'u1', day: day, kind: 'morning', text: 'سر خاص');
      await repo.setLine(userId: 'u2', day: day, kind: 'morning', text: 'شيء آخر');
      expect(await repo.forDay('u2', day), isNot(predicate((MomentDay? x) => x?.morning == 'سر خاص')));
      expect((await repo.recent('u2')).map((m) => m.morning), <String?>['شيء آخر']);
      final mine = jsonEncode(await db.exportAll(onlyUserId: 'u1'));
      expect(mine.contains('سر خاص'), isTrue);
      expect(mine.contains('شيء آخر'), isFalse);
    });

    test('recent lists newest first and honours the limit', () async {
      for (var i = 1; i <= 20; i++) {
        await repo.setLine(userId: 'u1', day: DateTime(2026, 11, i), kind: 'evening', text: 'يوم $i');
      }
      final r = await repo.recent('u1');
      expect(r, hasLength(14));
      expect(r.first.day, '2026-11-20');
      expect(r.last.day, '2026-11-07');
      expect(await repo.recent('u1', limit: 3), hasLength(3));
    });
  });
}
