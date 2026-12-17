/// مستودع لوحة الرؤية. يكتب `visionItems` وصور `images` الخاصة ببطاقاتها فقط.
library glowara.repositories.vision;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/vision_models.dart';
import 'package:glowara/core/repositories/image_repository.dart';

class VisionRepository {
  VisionRepository(this._db);

  final LocalDatabase _db;

  static const String _store = 'visionItems';

  Future<List<VisionItem>> all(String userId) async {
    final list = await _db.list(_store, VisionItem.fromJson, filter: Filter.equals('userId', userId));
    return list.whereType<VisionItem>().toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<VisionItem?> byId(String userId, String id) async {
    final v = await _db.byId(_store, id, VisionItem.fromJson);
    return v != null && v.userId == userId ? v : null;
  }

  /// يحفظ بطاقة (جديدة إن كان [id] فارغًا). النص مطلوب ويُقصّ.
  Future<VisionItem> save({required String userId, String? id, required String text, int tone = 0, DateTime? now}) async {
    var t = text.trim();
    if (t.isEmpty) throw StateError('empty text');
    if (t.length > kVisionTextMax) t = t.substring(0, kVisionTextMax);
    final stamp = now ?? DateTime.now();
    final existing = id == null ? null : await byId(userId, id);
    if (existing == null && (await all(userId)).length >= kMaxVisionItems) throw StateError('too many items');
    final item = VisionItem(
      id: existing?.id ?? VisionItem.newId(),
      userId: userId,
      text: t,
      tone: tone >= 0 && tone < kVisionTones ? tone : 0,
      createdAt: existing?.createdAt ?? stamp,
      updatedAt: stamp,
    );
    await _db.put(_store, item.id, item.toJson());
    return item;
  }

  /// يحذف البطاقة وصورتها معًا.
  Future<void> delete(String userId, String id) async {
    if (await byId(userId, id) == null) return;
    await _db.delete(_store, id);
    await ImageRepository(_db).remove(userId, id);
  }
}
