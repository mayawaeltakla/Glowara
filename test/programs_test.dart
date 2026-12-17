import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/models/program_models.dart';
import 'package:glowara/core/repositories/program_repository.dart';

import 'support/test_db.dart';

void main() {
  test('content: every program has 14 steps in both languages, ids without underscore', () {
    expect(kPrograms.length, 3);
    for (final p in kPrograms) {
      expect(p.id.contains('_'), false);
      expect(p.days, 14);
      for (var n = 1; n <= p.days; n++) {
        expect(p.stepFor(n, 'ar').trim(), isNotEmpty, reason: '${p.id} $n ar');
        expect(p.stepFor(n, 'en').trim(), isNotEmpty, reason: '${p.id} $n en');
      }
      expect(p.titleFor('ar'), isNotEmpty);
      expect(p.introFor('en'), isNotEmpty);
    }
    expect(programById('nope'), isNull);
  });

  test('one step a day; next day waits unless forced; missing days never punish', () async {
    final db = await openTestDatabase();
    final repo = ProgramRepository(db);
    final d1 = DateTime(2026, 12, 15);
    expect(await repo.completeNext('u1', 'reading', today: d1), ProgramStepResult.notStarted);
    await repo.start('u1', 'reading');
    expect(await repo.completeNext('u1', 'reading', today: d1), ProgramStepResult.done);
    expect(await repo.completeNext('u1', 'reading', today: d1), ProgramStepResult.waitForTomorrow);
    // بعد أيام من الغياب نكمل من الخطوة 2 دون أي أثر.
    expect(await repo.completeNext('u1', 'reading', today: DateTime(2026, 12, 20)), ProgramStepResult.done);
    expect((await repo.get('u1', 'reading'))!.doneDays, <int>[1, 2]);
    expect((await repo.get('u1', 'reading'))!.nextDay(14), 3);
    expect(await repo.completeNext('u1', 'nope', today: d1), ProgramStepResult.unknownProgram);
  });

  test('finishing, restart, isolation between users', () async {
    final db = await openTestDatabase();
    final repo = ProgramRepository(db);
    await repo.start('u1', 'exams');
    ProgramStepResult? last;
    for (var i = 0; i < 14; i++) {
      last = await repo.completeNext('u1', 'exams', today: DateTime(2026, 12, 15), force: true);
    }
    expect(last, ProgramStepResult.finished);
    final run = (await repo.get('u1', 'exams'))!;
    expect(run.finished, true);
    expect(run.nextDay(14), isNull);
    expect(await repo.completeNext('u1', 'exams', today: DateTime(2026, 12, 16)), ProgramStepResult.finished);
    expect(await repo.get('u2', 'exams'), isNull);
    expect(await repo.all('u2'), isEmpty);
    await repo.leave('u1', 'exams');
    expect(await repo.get('u1', 'exams'), isNull);
    expect(await repo.start('u1', 'bogus'), isNull);
  });

  test('no score, streak or percentage wording or code in the programs feature', () {
    for (final p in <String>['lib/core/models/program_models.dart', 'lib/core/repositories/program_repository.dart', 'lib/features/programs/programs_screen.dart']) {
      final t = File(p).readAsStringSync().toLowerCase();
      for (final bad in <String>['streak', 'score', 'percent', 'package:http', 'share_plus', 'usage_counter', 'assistant_client']) {
        expect(t.contains(bad), false, reason: '$p must not contain $bad');
      }
    }
  });
}
