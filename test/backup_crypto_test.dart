import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/security/backup_crypto.dart';

const int _fast = 1000; // للاختبارات فقط؛ الإنتاج 600000.
const String _pw = 'long enough pass 1';

void main() {
  final backup = jsonEncode(<String, Object>{
    'app': 'glowara',
    'schemaVersion': 2,
    'data': <String, Object>{'journal': <String>['سرّ مايا الخاص UNIQUE_MARKER_123']},
  });

  test('round trip restores the exact text, Arabic password included', () async {
    final env = await BackupCrypto.encrypt(backup, _pw, kdfIterations: _fast);
    expect(await BackupCrypto.decrypt(env, _pw), backup);
    final env2 = await BackupCrypto.encrypt(backup, 'كلمة سر عربية طويلة', kdfIterations: _fast);
    expect(await BackupCrypto.decrypt(env2, 'كلمة سر عربية طويلة'), backup);
  });

  test('envelope never contains the plaintext, and is random per call', () async {
    final a = await BackupCrypto.encrypt(backup, _pw, kdfIterations: _fast);
    final b = await BackupCrypto.encrypt(backup, _pw, kdfIterations: _fast);
    expect(a.contains('UNIQUE_MARKER_123'), false);
    expect(a.contains('journal'), false);
    expect(a, isNot(b));
    expect(BackupCrypto.isEncrypted(a), true);
  });

  test('wrong password is refused with a distinct error', () async {
    final env = await BackupCrypto.encrypt(backup, _pw, kdfIterations: _fast);
    await expectLater(BackupCrypto.decrypt(env, 'another password 22'), throwsA(isA<BackupWrongPassword>()));
    await expectLater(BackupCrypto.decrypt(env, ''), throwsA(isA<BackupWrongPassword>()));
  });

  test('any tampering is detected: ciphertext, mac, iterations header', () async {
    final env = jsonDecode(await BackupCrypto.encrypt(backup, _pw, kdfIterations: _fast)) as Map<String, dynamic>;
    String flip(String b64) {
      final bytes = base64Decode(b64);
      bytes[0] ^= 1;
      return base64Encode(bytes);
    }

    final badCt = Map<String, dynamic>.of(env)..['ct'] = flip(env['ct'] as String);
    final badMac = Map<String, dynamic>.of(env)..['mac'] = flip(env['mac'] as String);
    final badIter = Map<String, dynamic>.of(env)..['iterations'] = _fast + 1;
    for (final t in <Map<String, dynamic>>[badCt, badMac, badIter]) {
      await expectLater(BackupCrypto.decrypt(jsonEncode(t), _pw), throwsA(isA<BackupWrongPassword>()));
    }
  });

  test('malformed or hostile envelopes are rejected before any heavy work', () async {
    final env = jsonDecode(await BackupCrypto.encrypt(backup, _pw, kdfIterations: _fast)) as Map<String, dynamic>;
    final huge = Map<String, dynamic>.of(env)..['iterations'] = 999999999;
    final zero = Map<String, dynamic>.of(env)..['iterations'] = 0;
    final noSalt = Map<String, dynamic>.of(env)..remove('salt');
    final wrongVersion = Map<String, dynamic>.of(env)..['version'] = 99;
    for (final t in <Object>[huge, zero, noSalt, wrongVersion, 'not json', '[]']) {
      final text = t is String ? t : jsonEncode(t);
      await expectLater(BackupCrypto.decrypt(text, _pw), throwsA(isA<FormatException>()));
    }
  });

  test('password rules and detection of plain backups', () async {
    await expectLater(BackupCrypto.encrypt(backup, 'short', kdfIterations: _fast), throwsArgumentError);
    expect(BackupCrypto.isEncrypted(backup), false);
    expect(BackupCrypto.isEncrypted('garbage'), false);
    expect(BackupCrypto.isEncrypted('{"app":"other","format":"encrypted-backup"}'), false);
  });

  test('production parameters meet the documented floor', () {
    expect(BackupCrypto.iterations, greaterThanOrEqualTo(600000));
    expect(BackupCrypto.minPasswordLength, greaterThanOrEqualTo(8));
  });
}
