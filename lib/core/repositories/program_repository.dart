/// مستودع برامجي. يكتب `programRuns` و`programPacks` وحدهما ولا يقرأه سوى شاشات البرامج.
library glowara.repositories.program;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/program_models.dart';
import 'package:glowara/core/models/program_pack.dart';

enum ProgramStepResult { done, finished, waitForTomorrow, notStarted, unknownProgram }

class ProgramRepository {
  ProgramRepository(this._db);

  final LocalDatabase _db;

  static const String _store = 'programRuns';
  static const String _packs = 'programPacks';

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<List<ProgramPack>> packs(String userId) async {
    final list = await _db.list(_packs, ProgramPack.fromJson, filter: Filter.equals('userId', userId));
    return list.whereType<ProgramPack>().toList();
  }

  /// يحمّل حزم المستخدمة إلى قائمة البرامج المتاحة (يستبدل ما حُمّل سابقًا).
  Future<List<ProgramPack>> activatePacks(String userId) async {
    final list = await packs(userId);
    importedPrograms = <ProgramDef>[for (final p in list) p.toDef()];
    return list;
  }

  /// يضيف حزمة بعد موافقة المستخدمة. يعيد false إن بلغت الحد (الحزمة المكررة تُعدّ نجاحًا).
  Future<bool> importPack(String userId, ProgramPack pack) async {
    final existing = await packs(userId);
    if (existing.any((p) => p.id == pack.id)) return true;
    if (existing.length >= kPackMaxPerUser) return false;
    await _db.put(_packs, '${userId}_${pack.id}', pack.toJson(userId));
    await activatePacks(userId);
    return true;
  }

  /// يحذف الحزمة وتقدّمها (بقرار المستخدمة).
  Future<void> removePack(String userId, String packId) async {
    await _db.delete(_packs, '${userId}_$packId');
    await leave(userId, packId);
    await activatePacks(userId);
  }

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
    await activatePacks(userId);
    if (programById(programId) == null) return null;
    final existing = await get(userId, programId);
    if (existing != null) return existing;
    final run = ProgramRun(id: ProgramRun.idFor(userId, programId), userId: userId, programId: programId, startedAt: now ?? DateTime.now());
    await _db.put(_store, run.id, run.toJson());
    return run;
  }

  /// يُنجز الخطوة التالية. بعد إنجاز خطوة اليوم تنتظر التالية للغد ما لم يُطلب [force].
  Future<ProgramStepResult> completeNext(String userId, String programId, {required DateTime today, bool force = false}) async {
    await activatePacks(userId);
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
