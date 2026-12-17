/// مستودع التحدّيات اللطيفة. يكتب `challenges` وحدها ولا يقرأ ميزة أخرى.
library glowara.repositories.challenge;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/challenge_models.dart';

class ChallengeRepository {
  ChallengeRepository(this._db);

  final LocalDatabase _db;

  static const String _store = 'challenges';

  Future<List<Challenge>> all(String userId) async {
    final list = await _db.list(_store, Challenge.fromJson, filter: Filter.equals('userId', userId));
    final out = list.whereType<Challenge>().toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  Future<Challenge?> byId(String userId, String id) async {
    final c = await _db.byId(_store, id, Challenge.fromJson);
    return c != null && c.userId == userId ? c : null;
  }

  /// يبدأ تحدّيًا جديدًا اليوم. العنوان مطلوب ويُقصّ، والمدة من القائمة المسموحة.
  Future<Challenge> create({required String userId, required String title, required int days, required DateTime today, DateTime? now}) async {
    var t = title.trim();
    if (t.isEmpty) throw StateError('empty title');
    if (t.length > kChallengeTitleMax) t = t.substring(0, kChallengeTitleMax);
    if ((await all(userId)).length >= kMaxChallenges) throw StateError('too many challenges');
    final c = Challenge(
      id: Challenge.newId(),
      userId: userId,
      title: t,
      days: kChallengeLengths.contains(days) ? days : 14,
      start: challengeDayKey(today),
      createdAt: now ?? DateTime.now(),
    );
    await _db.put(_store, c.id, c.toJson());
    return c;
  }

  /// يعلّم/يلغي حضور يوم. فقط الأيام داخل نافذة التحدّي وحتى اليوم (لا مستقبل).
  /// يرجع false إن كان اليوم غير صالح.
  Future<bool> toggleDay(String userId, String id, DateTime day, {required DateTime today}) async {
    final c = await byId(userId, id);
    if (c == null) return false;
    final d = DateTime(day.year, day.month, day.day);
    final t = DateTime(today.year, today.month, today.day);
    if (d.isAfter(t) || c.dayNumber(d) == null) return false;
    final key = challengeDayKey(d);
    final next = <String>{...c.checkIns};
    if (!next.remove(key)) next.add(key);
    final updated = Challenge(id: c.id, userId: c.userId, title: c.title, days: c.days, start: c.start, checkIns: next, createdAt: c.createdAt);
    await _db.put(_store, c.id, updated.toJson());
    return true;
  }

  Future<void> delete(String userId, String id) async {
    if (await byId(userId, id) != null) await _db.delete(_store, id);
  }
}
