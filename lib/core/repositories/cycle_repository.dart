/// مستودع دورتي والحمل. يكتب `cycleDays` و`pregnancy` وحدهما، ولا يقرأه سوى شاشات
/// «دورتي» (حارس الخصوصية في الاختبارات يمنع غير ذلك).
library glowara.repositories.cycle;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/cycle_models.dart';

class CycleRepository {
  CycleRepository(this._db);

  final LocalDatabase _db;

  static const String _days = 'cycleDays';
  static const String _pregnancy = 'pregnancy';

  Future<CycleDay?> forDay(String userId, DateTime day) async {
    final d = await _db.byId(_days, CycleDay.idFor(userId, cycleDateKey(day)), CycleDay.fromJson);
    return d != null && d.userId == userId ? d : null;
  }

  /// يحفظ ما سُجّل ليوم. يوم فارغ تمامًا يُحذف سجله.
  Future<CycleDay?> setDay({
    required String userId,
    required DateTime day,
    required bool period,
    String? flow,
    Set<String> symptoms = const <String>{},
    DateTime? now,
  }) async {
    final id = CycleDay.idFor(userId, cycleDateKey(day));
    final record = CycleDay(
      id: id,
      userId: userId,
      day: cycleDateKey(day),
      period: period,
      flow: period && kCycleFlows.contains(flow) ? flow : null,
      symptoms: <String>{for (final s in symptoms) if (kCycleSymptoms.contains(s)) s},
      updatedAt: now ?? DateTime.now(),
    );
    if (record.isBlank) {
      if (await forDay(userId, day) != null) await _db.delete(_days, id);
      return null;
    }
    await _db.put(_days, id, record.toJson());
    return record;
  }

  Future<List<CycleDay>> all(String userId) async {
    final list = await _db.list(_days, CycleDay.fromJson, filter: Filter.equals('userId', userId));
    return list.whereType<CycleDay>().toList()..sort((a, b) => a.day.compareTo(b.day));
  }

  Future<CycleSummary> summary(String userId, DateTime today) async => computeCycleSummary(await all(userId), today);

  Future<PregnancyRecord?> pregnancy(String userId) async {
    final p = await _db.byId(_pregnancy, PregnancyRecord.idFor(userId), PregnancyRecord.fromJson);
    return p != null && p.userId == userId ? p : null;
  }

  Future<PregnancyRecord> setPregnancy(String userId, DateTime lmp, {DateTime? now}) async {
    final r = PregnancyRecord(id: PregnancyRecord.idFor(userId), userId: userId, lmp: cycleDateKey(lmp), updatedAt: now ?? DateTime.now());
    await _db.put(_pregnancy, r.id, r.toJson());
    return r;
  }

  Future<void> clearPregnancy(String userId) async {
    if (await pregnancy(userId) != null) await _db.delete(_pregnancy, PregnancyRecord.idFor(userId));
  }
}
