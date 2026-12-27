import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/security/password_hasher.dart';

String _hex(List<int> bytes) => bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// pbkdf2Async يجب أن يعطي المخرجات نفسها بايت ببايت كالدالة المتزامنة، ويتجنب
/// تجميد الواجهة (isolate على المنصات الأصلية، وخيط التنفيذ الحالي على الويب).
void main() {
  final salt = utf8.encode('salt');

  group('PasswordHasher.pbkdf2Async known vectors (RFC 7914 / widely published)', () {
    test('1 iteration', () async {
      expect(
        _hex(await PasswordHasher.pbkdf2Async('password', salt, 1)),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );
    });
    test('2 iterations', () async {
      expect(
        _hex(await PasswordHasher.pbkdf2Async('password', salt, 2)),
        'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43',
      );
    });
    test('4096 iterations', () async {
      expect(
        _hex(await PasswordHasher.pbkdf2Async('password', salt, 4096)),
        'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a',
      );
    });
  });

  group('values produced by an independent implementation (Python hashlib)', () {
    test('Arabic password with Arabic-Indic digits, UTF-8', () async {
      final out = await PasswordHasher.pbkdf2Async('كلمة سر طويلة ١٢٣', utf8.encode('salt-ar'), 1000);
      expect(_hex(out), 'b9335fe81657e4c2bd575e493f38f2286f56d0493377881dcdbe4ef26ad9ef44');
    });
    test('accented letters and an emoji, binary salt', () async {
      final out = await PasswordHasher.pbkdf2Async('pässwörd🔒', List<int>.generate(16, (i) => i), 500);
      expect(_hex(out), '415d89170f9f432e5eb628455b12668f544bd654af9c627f574c2c2ec19d6a74');
    });
    test('64-byte output length', () async {
      final out = await PasswordHasher.pbkdf2Async('password', salt, 3, length: 64);
      expect(
        _hex(out),
        'ad35240ac683febfaf3cd49d845473fbbbaa2437f5f82d5a415ae00ac76c6bfccf9a9b8d6d2fe4a1e700c4460b040dbed692c1cb85a747f35588c08930fcfc41',
      );
    });
  });

  group('async equals sync, byte for byte', () {
    const passwords = <String>['', 'a', 'secret1', 'كلمة المرور', 'مرحبا 123 !@#', 'x' * 200];
    for (final password in passwords) {
      test('password of ${password.length} chars', () async {
        final s = Uint8List.fromList(List<int>.generate(16, (i) => i * 7 % 256));
        final sync = PasswordHasher.pbkdf2(password, s, 321);
        final async = await PasswordHasher.pbkdf2Async(password, s, 321);
        expect(async, sync);
        expect(async.length, PasswordHasher.hashLength);
      });
    }

    test('the caller\'s salt list is not modified', () async {
      final s = List<int>.generate(16, (i) => i);
      final before = List<int>.from(s);
      await PasswordHasher.pbkdf2Async('password', s, 10);
      expect(s, before);
    });
  });

  group('errors reach the caller', () {
    test('zero iterations', () async {
      await expectLater(PasswordHasher.pbkdf2Async('x', salt, 0), throwsArgumentError);
    });
    test('negative iterations', () async {
      await expectLater(PasswordHasher.pbkdf2Async('x', salt, -5), throwsArgumentError);
    });
  });
}
