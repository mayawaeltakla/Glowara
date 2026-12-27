import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/repositories/auth_repository.dart';
import 'package:glowara/core/security/password_hasher.dart';
import 'package:glowara/core/security/privacy_service.dart';

import 'support/test_db.dart';

/// الاشتقاق صار في isolate، لكن صيغة التخزين وسلوك الدخول والـPIN كما كانا.
// كلمة مرور وهمية للاختبار فقط.
const String _arabicPw = 'كلمة مرور عربية'; // secret-scan: allow
const String _arabicPwTypo = 'كلمة مرور عربيه'; // secret-scan: allow

void main() {
  late LocalDatabase db;

  setUp(() async {
    db = await openTestDatabase();
  });

  Future<Map<String, Object?>> userRecord() async {
    final users = await db.list('users', (m) => m);
    expect(users, hasLength(1));
    return Map<String, Object?>.from(users.single as Map);
  }

  group('AuthRepository', () {
    test('stored record keeps the same format and equals the synchronous derivation', () async {
      final auth = AuthRepository(db, iterations: 25);
      final result = await auth.register(email: 'a@b.co', password: _arabicPw, name: '');
      expect(result.ok, isTrue);

      final record = await userRecord();
      expect(record['iterations'], 25);
      final salt = base64Decode(record['salt']! as String);
      expect(salt.length, PasswordHasher.saltLength);
      final expected = base64Encode(PasswordHasher.pbkdf2(_arabicPw, salt, 25));
      expect(record['hash'], expected);
      expect(base64Decode(record['hash']! as String).length, PasswordHasher.hashLength);
    });

    test('Arabic password: right one logs in, wrong one does not', () async {
      final auth = AuthRepository(db, iterations: 10);
      await auth.register(email: 'a@b.co', password: _arabicPw, name: '');
      await auth.logout();

      expect((await auth.login(email: 'a@b.co', password: _arabicPw)).ok, isTrue);
      await auth.logout();
      final wrong = await auth.login(email: 'a@b.co', password: _arabicPwTypo);
      expect(wrong.ok, isFalse);
      expect(wrong.error, 'wrong_password');
    });

    test('an older hash with fewer iterations still logs in and is upgraded', () async {
      final old = AuthRepository(db, iterations: 5);
      await old.register(email: 'a@b.co', password: 'secret1', name: '');
      expect((await userRecord())['iterations'], 5);
      final oldSalt = (await userRecord())['salt'];

      final current = AuthRepository(db, iterations: 20);
      final login = await current.login(email: 'a@b.co', password: 'secret1');
      expect(login.ok, isTrue);

      final record = await userRecord();
      expect(record['iterations'], 20);
      expect(record['salt'], isNot(oldSalt));
      final expected = base64Encode(PasswordHasher.pbkdf2('secret1', base64Decode(record['salt']! as String), 20));
      expect(record['hash'], expected);

      await current.logout();
      expect((await current.login(email: 'a@b.co', password: 'secret1')).ok, isTrue);
    });

    test('if the hash upgrade fails the user still logs in and the old hash is kept', () async {
      await AuthRepository(db, iterations: 5).register(email: 'a@b.co', password: 'secret1', name: '');
      final before = await userRecord();

      // اشتقاق يفشل فقط عند طلب العدد الجديد (الترقية)، ويعمل للتحقق القديم.
      final flaky = AuthRepository(
        db,
        iterations: 20,
        derive: (password, salt, iterations) async {
          if (iterations == 20) throw StateError('upgrade failed');
          return PasswordHasher.pbkdf2Async(password, salt, iterations);
        },
      );
      final result = await flaky.login(email: 'a@b.co', password: 'secret1');
      expect(result.ok, isTrue);
      expect(result.user, isNotNull);

      final after = await userRecord();
      expect(after['hash'], before['hash']);
      expect(after['salt'], before['salt']);
      expect(after['iterations'], 5);

      // وفي الدخول التالي تنجح الترقية.
      await flaky.logout();
      final healthy = AuthRepository(db, iterations: 20);
      expect((await healthy.login(email: 'a@b.co', password: 'secret1')).ok, isTrue);
      expect((await userRecord())['iterations'], 20);
    });

    test('a wrong password is still refused when the upgrade path is broken', () async {
      await AuthRepository(db, iterations: 5).register(email: 'a@b.co', password: 'secret1', name: '');
      final flaky = AuthRepository(
        db,
        iterations: 20,
        derive: (password, salt, iterations) async {
          if (iterations == 20) throw StateError('upgrade failed');
          return PasswordHasher.pbkdf2Async(password, salt, iterations);
        },
      );
      final result = await flaky.login(email: 'a@b.co', password: 'secret2'); // secret-scan: allow
      expect(result.ok, isFalse);
      expect(result.error, 'wrong_password');
    });

    test('a hashing failure on register becomes a result, stores nothing', () async {
      final auth = AuthRepository(db, iterations: 0);
      final result = await auth.register(email: 'a@b.co', password: 'secret1', name: '');
      expect(result.ok, isFalse);
      expect(result.error, 'register_failed');
      expect(await db.count('users'), 0);
      expect(await auth.currentUser(), isNull);
    });

    test('a hashing failure on login becomes login_failed, not an exception', () async {
      await AuthRepository(db, iterations: 10).register(email: 'a@b.co', password: 'secret1', name: '');
      final record = await userRecord();
      await db.put('users', record['id']! as String, <String, dynamic>{...record, 'iterations': 0});

      final result = await AuthRepository(db, iterations: 10).login(email: 'a@b.co', password: 'secret1');
      expect(result.ok, isFalse);
      expect(result.error, 'login_failed');
    });
  });

  group('PrivacyService PIN', () {
    test('stored PIN hash equals the synchronous derivation and verifies', () async {
      final privacy = PrivacyService(db, iterations: 30);
      await privacy.setPin('٤٥٦٧');
      final salt = base64Decode((await db.getSetting('pin_salt'))! as String);
      expect(
        await db.getSetting('pin_hash'),
        base64Encode(PasswordHasher.pbkdf2('٤٥٦٧', salt, 30)),
      );
      expect(await db.getSetting('pin_iterations'), 30);
      expect(await privacy.verifyPin('٤٥٦٧'), isTrue);
      expect(await privacy.verifyPin('4567'), isFalse);
    });

    test('a derivation error is not counted as a wrong attempt', () async {
      final privacy = PrivacyService(db, iterations: 10);
      await privacy.setPin('1234');
      await db.setSetting('pin_iterations', 0); // تالف عمدًا
      expect(await privacy.verifyPin('1234'), isFalse);
      expect(await db.getSetting('pin_failed'), isNull);
      expect(await privacy.lockRemaining(), Duration.zero);
    });

    test('verifyPinDetailed tells a derivation error apart from a wrong PIN', () async {
      final privacy = PrivacyService(db, iterations: 10);
      await privacy.setPin('1234');
      expect(await privacy.verifyPinDetailed('0000'), PinCheck.wrong);
      expect(await db.getSetting('pin_failed'), 1);
      expect(await privacy.verifyPinDetailed('1234'), PinCheck.ok);
      await db.setSetting('pin_iterations', 0);
      expect(await privacy.verifyPinDetailed('1234'), PinCheck.error);
      expect(await db.getSetting('pin_failed'), isNull); // لم يُحتسب خطأً، وتصفّر العدّاد سابقًا.
    });
  });
}
