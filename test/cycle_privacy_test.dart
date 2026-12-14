// حارس الخصوصية: بيانات الدورة والحمل تُقرأ من شاشة «دورتي» وحدها.
// لا الملخص ولا الرؤى ولا الودجت ولا المساعد ولا العدّ ولا المشاركة تلمسها.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cycle data is referenced only by the cycle feature files', () {
    const allowed = <String>{
      'lib/core/models/cycle_models.dart',
      'lib/core/repositories/cycle_repository.dart',
      'lib/features/cycle/cycle_screen.dart',
      'lib/core/db/collection_registry.dart', // يسجّل الاسمين فقط
      'lib/app.dart', // المسار فقط (استيراد الشاشة)
    };
    final needles = <String>[
      'cycle_models.dart',
      'cycle_repository.dart',
      'CycleRepository',
      "'cycleDays'",
      "'pregnancy'",
      'computeCycleSummary',
      'computePregnancy',
    ];
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final path = f.path.replaceAll(r'\', '/');
      if (allowed.contains(path)) continue;
      final text = f.readAsStringSync();
      for (final n in needles) {
        if (text.contains(n)) offenders.add('$path -> $n');
      }
    }
    expect(offenders, isEmpty, reason: 'cycle data must not leak into other features');
  });

  test('cycle files do not use network, sharing or analytics code', () {
    for (final p in <String>['lib/core/models/cycle_models.dart', 'lib/core/repositories/cycle_repository.dart', 'lib/features/cycle/cycle_screen.dart']) {
      final t = File(p).readAsStringSync();
      for (final bad in <String>['package:http', 'share_plus', 'usage_counter', 'assistant_client', 'widget_sync']) {
        expect(t.contains(bad), false, reason: '$p must not use $bad');
      }
    }
  });
}
