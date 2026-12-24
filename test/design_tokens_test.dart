import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/theme/glow_domains.dart';

void main() {
  test('caption and secondary font sizes come from tokens, not literals', () {
    final offenders = <String>[];
    final files = <File>[
      for (final dir in <String>['lib/features', 'lib/core/widgets'])
        ...Directory(dir)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart')),
    ];
    final literal = RegExp(r'fontSize: 1[23](?![\d.])');
    for (final f in files) {
      if (literal.hasMatch(f.readAsStringSync())) offenders.add(f.path);
    }
    expect(offenders, isEmpty, reason: 'use GlowType.caption / GlowType.secondary');
  });

  test('token values are the ones the screens always used (no visual change)', () {
    expect(GlowType.caption, 12);
    expect(GlowType.secondary, 13);
  });
}
