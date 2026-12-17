// بيانات الصيام تُقرأ من شاشة «رمضان والقضاء» وحدها، ولا شيء فيها يشبه نقاطًا أو سلاسل.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fasting data is referenced only by its own files', () {
    const allowed = <String>{
      'lib/core/models/fasting_models.dart',
      'lib/core/repositories/fasting_repository.dart',
      'lib/features/ramadan/ramadan_screen.dart',
      'lib/core/db/collection_registry.dart',
      'lib/app.dart',
    };
    final needles = <String>['fasting_models.dart', 'fasting_repository.dart', 'FastingRepository', "'fastDays'", "'fastingOwed'"];
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final path = f.path.replaceAll(r'\', '/');
      if (allowed.contains(path)) continue;
      final text = f.readAsStringSync();
      for (final n in needles) {
        if (text.contains(n)) offenders.add('$path -> $n');
      }
    }
    expect(offenders, isEmpty);
  });

  test('no streak, percentage or score wording or code in the fasting feature', () {
    for (final p in <String>['lib/core/models/fasting_models.dart', 'lib/core/repositories/fasting_repository.dart', 'lib/features/ramadan/ramadan_screen.dart']) {
      final t = File(p).readAsStringSync().toLowerCase();
      for (final bad in <String>['streak', 'score', 'percent', 'package:http', 'share_plus', 'usage_counter', 'assistant_client', 'widget_sync']) {
        expect(t.contains(bad), false, reason: '$p must not contain $bad');
      }
    }
  });
}
