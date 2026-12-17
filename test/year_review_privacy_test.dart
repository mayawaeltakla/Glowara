// مراجعة السنة لا تقرأ بيانات خاصة (مذكرات، مزاج، ركني، دورة، صحة).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('year review reads only dreams, books and milestones', () {
    for (final p in <String>['lib/core/models/year_review_models.dart', 'lib/features/year_review/year_review_screen.dart']) {
      final t = File(p).readAsStringSync();
      for (final bad in <String>['journal', 'mood', 'corner', 'cycle', 'health', 'package:http', 'share_plus', 'usage_counter', 'assistant_client']) {
        expect(t.toLowerCase().contains(bad), false, reason: '$p must not touch $bad');
      }
    }
  });
}
