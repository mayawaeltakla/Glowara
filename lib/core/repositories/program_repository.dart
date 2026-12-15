/// مستودع برامجي. يكتب `programRuns` وحده ولا يقرأه سوى شاشات البرامج.
library glowara.repositories.program;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/program_models.dart';

enum ProgramStepResult { done, finished, waitForTomorrow, notStarted, unknownProgram }

class ProgramRepository {
  ProgramRepository(this._db);

  final LocalDatabase _db;

  static const String _store = 'programRuns';

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<ProgramRun?> get(String userId, String programId) async {
    final r = await _db.byId(_store, ProgramRun.idFor(userId, programId), ProgramRun.fromJson);
    return r != null && r.userId == userId ? r : null;
  }

  Future<List<ProgramRun>> all(String userId) async {
    final list = await _db.list(_store, ProgramRun.fromJson, filter: Filter.equals('userId', userId));
    return list.whereType<ProgramRun>().toList();
  }

  /// يبدأ البرنامج (أو يعيد الموجود كما هو إن كان قد بدأ).
  Future<ProgramRun?> start(String userId, String programId, {DateTime? now}) async {
    if (programById(programId) == null) return null;
    final existing = await get(userId, programId);
    if (existing != null) return existing;
    final run = ProgramRun(id: ProgramRun.idFor(userId, programId), userId: userId, programId: programId, startedAt: now ?? DateTime.now());
    await _db.put(_store, run.id, run.toJson());
    return run;
  }

  /// يُنجز الخطوة التالية. بعد إنجاز خطوة اليوم تنتظر التالية للغد ما لم يُطلب [force].
  Future<ProgramStepResult> completeNext(String userId, String programId, {required DateTime today, bool force = false}) async {
    final def = programById(programId);
    if (def == null) return ProgramStepResult.unknownProgram;
    final run = await get(userId, programId);
    if (run == null) return ProgramStepResult.notStarted;
    final next = run.nextDay(def.days);
    if (next == null) return ProgramStepResult.finished;
    final key = dayKey(today);
    if (!force && run.lastDoneOn == key) return ProgramStepResult.waitForTomorrow;
    final done = <int>[...run.doneDays, next]..sort();
    final finished = done.length >= def.days;
    final updated = ProgramRun(
      id: run.id,
      userId: run.userId,
      programId: run.programId,
      startedAt: run.startedAt,
      doneDays: done,
      lastDoneOn: key,
      finishedAt: finished ? today : null,
    );
    await _db.put(_store, updated.id, updated.toJson());
    return finished ? ProgramStepResult.finished : ProgramStepResult.done;
  }

  /// يترك البرنامج ويمسح تقدّمه (بقرار المستخدمة).
  Future<void> leave(String userId, String programId) async {
    if (await get(userId, programId) != null) await _db.delete(_store, ProgramRun.idFor(userId, programId));
  }
}
