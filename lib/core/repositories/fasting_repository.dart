/// مستودع رمضان وقضاء الصيام. يكتب `fastDays` و`fastingOwed` وحدهما، ولا يقرأه سوى
/// شاشة «رمضان والقضاء».
library glowara.repositories.fasting;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/fasting_models.dart';

class FastingRepository {
  FastingRepository(this._db);

  final LocalDatabase _db;

  static const String _days = 'fastDays';
  static const String _owed = 'fastingOwed';

  static String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<FastDay?> forDay(String userId, DateTime day) async {
    final d = await _db.byId(_days, FastDay.idFor(userId, key(day)), FastDay.fromJson);
    return d != null && d.userId == userId ? d : null;
  }

  /// يضبط نوع اليوم؛ [kind] null يمسح السجل. يوم واحد له نوع واحد فقط.
  Future<void> setDay(String userId, DateTime day, String? kind, {DateTime? now}) async {
    final id = FastDay.idFor(userId, key(day));
    if (kind == null) {
      if (await forDay(userId, day) != null) await _db.delete(_days, id);
      return;
    }
    if (!kFastKinds.contains(kind)) throw ArgumentError('kind');
    final r = FastDay(id: id, userId: userId, day: key(day), kind: kind, updatedAt: now ?? DateTime.now());
    await _db.put(_days, id, r.toJson());
  }

  Future<List<FastDay>> all(String userId) async {
    final list = await _db.list(_days, FastDay.fromJson, filter: Filter.equals('userId', userId));
    return list.whereType<FastDay>().toList()..sort((a, b) => a.day.compareTo(b.day));
  }

  Future<int> base(String userId) async {
    final o = await _db.byId(_owed, FastingOwed.idFor(userId), FastingOwed.fromJson);
    return o != null && o.userId == userId ? o.base : 0;
  }

  Future<void> setBase(String userId, int value, {DateTime? now}) async {
    final v = value.clamp(0, kOwedBaseMax);
    final r = FastingOwed(id: FastingOwed.idFor(userId), userId: userId, base: v, updatedAt: now ?? DateTime.now());
    await _db.put(_owed, r.id, r.toJson());
  }

  Future<int> remaining(String userId) async {
    final days = await all(userId);
    return qadaRemaining(
      base: await base(userId),
      missed: days.where((d) => d.kind == 'missed').length,
      madeUp: days.where((d) => d.kind == 'qada').length,
    );
  }
}
