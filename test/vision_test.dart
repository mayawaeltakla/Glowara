import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/models/vision_models.dart';
import 'package:glowara/core/repositories/image_repository.dart';
import 'package:glowara/core/repositories/vision_repository.dart';

import 'support/test_db.dart';

final Uint8List _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

void main() {
  test('save trims and cuts text, text required, tone clamped, update keeps createdAt', () async {
    final db = await openTestDatabase();
    final repo = VisionRepository(db);
    final a = await repo.save(userId: 'u1', text: '  ${'ك' * 100}  ', tone: 99, now: DateTime(2026, 1, 1));
    expect(a.text.length, kVisionTextMax);
    expect(a.tone, 0);
    await expectLater(repo.save(userId: 'u1', text: '  '), throwsStateError);
    final b = await repo.save(userId: 'u1', id: a.id, text: 'x', tone: 3, now: DateTime(2026, 3, 1));
    expect(b.id, a.id);
    expect(b.createdAt, a.createdAt);
    expect(b.tone, 3);
  });

  test('cap of 12 cards; another user is independent and cannot overwrite', () async {
    final db = await openTestDatabase();
    final repo = VisionRepository(db);
    for (var i = 0; i < kMaxVisionItems; i++) {
      await repo.save(userId: 'u1', text: 'c$i');
    }
    await expectLater(repo.save(userId: 'u1', text: 'one too many'), throwsStateError);
    final first = (await repo.all('u1')).first;
    final other = await repo.save(userId: 'u2', id: first.id, text: 'theirs');
    expect(other.id, isNot(first.id));
    expect(await repo.byId('u2', first.id), isNull);
    expect((await repo.byId('u1', first.id))!.text, first.text);
  });

  test('photos use ownerKind vision and are deleted with the card', () async {
    final db = await openTestDatabase();
    final repo = VisionRepository(db);
    final v = await repo.save(userId: 'u1', text: 'x');
    expect(await ImageRepository(db).set(userId: 'u1', ownerKind: 'vision', ownerId: v.id, bytes: _png), PhotoResult.saved);
    await repo.delete('u2', v.id); // ليست لها
    expect(await ImageRepository(db).get('u1', v.id), isNotNull);
    await repo.delete('u1', v.id);
    expect(await ImageRepository(db).get('u1', v.id), isNull);
    expect(await repo.byId('u1', v.id), isNull);
  });
}
