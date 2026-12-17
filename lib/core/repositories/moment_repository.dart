/// مستودع لحظة غلوارا. يكتب سجلات `moments` وحدها، ولا تغذّي أي ميزة أخرى.
library glowara.repositories.moment;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/moment_models.dart';
import 'package:glowara/core/utils/date_utils.dart';

class MomentRepository {
  MomentRepository(this._db);

  final LocalDatabase _db;

  static const String _store = 'moments';

  Future<MomentDay?> forDay(String userId, DateTime day) async {
    final m = await _db.byId(_store, MomentDay.idFor(userId, dateKey(day)), MomentDay.fromJson);
    return m != null && m.userId == userId ? m : null;
  }

  /// يحفظ سطر الصباح أو المساء ليوم. نص فارغ يمسح السطر، ويُحذف السجل إن فرغ كله.
  Future<MomentDay?> setLine({
    required String userId,
    required DateTime day,
    required String kind,
    required String text,
    DateTime? now,
  }) async {
    if (!kMomentKinds.contains(kind)) throw ArgumentError.value(kind, 'kind');
    var clean = text.trim();
    if (clean.length > kMomentLineMax) clean = clean.substring(0, kMomentLineMax);
    final existing = await forDay(userId, day);
    final id = MomentDay.idFor(userId, dateKey(day));
    final morning = kind == 'morning' ? (clean.isEmpty ? null : clean) : existing?.morning;
    final evening = kind == 'evening' ? (clean.isEmpty ? null : clean) : existing?.evening;
    if (morning == null && evening == null) {
      if (existing != null) await _db.delete(_store, id);
      return null;
    }
    final m = MomentDay(
      id: id,
      userId: userId,
      day: dateKey(day),
      morning: morning,
      evening: evening,
      updatedAt: now ?? DateTime.now(),
    );
    await _db.put(_store, id, m.toJson());
    return m;
  }

  /// آخر الأيام التي كتبت فيها شيئًا (الأحدث أولًا). للقراءة الهادئة فقط.
  Future<List<MomentDay>> recent(String userId, {int limit = 14}) async {
    final all = await _db.list(_store, MomentDay.fromJson, filter: Filter.equals('userId', userId));
    final mine = all.whereType<MomentDay>().where((m) => !m.isBlank).toList()..sort((a, b) => b.day.compareTo(a.day));
    return mine.take(limit).toList();
  }
}
