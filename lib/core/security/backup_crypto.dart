/// نسخة احتياطية مشفّرة بكلمة سر.
///
/// الصيغة: غلاف JSON (`format: encrypted-backup`) يحمل ملحًا ونونس عشوائيين وعدد
/// دورات الاشتقاق، والنص المشفّر بـ AES-256-GCM. المفتاح يُشتق من كلمة السر بـ
/// PBKDF2-HMAC-SHA256 (التنفيذ نفسه المستعمل لكلمات المرور)، والتشفير من حزمة
/// `cryptography` المدقّقة. ترويسة الغلاف مرتبطة بالتشفير (AAD)، فأي تعديل في عدد
/// الدورات أو الصيغة يُفشل فك التشفير. كلمة السر لا تُخزَّن ولا تُرسَل، ولا يمكن
/// استرجاعها: من ينساها يفقد القدرة على فتح هذا الملف.
library glowara.security.backup_crypto;

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:glowara/core/security/password_hasher.dart';

class BackupWrongPassword implements Exception {
  const BackupWrongPassword();
  @override
  String toString() => 'BackupWrongPassword';
}

class BackupCrypto {
  BackupCrypto._();

  /// عدد دورات الاشتقاق الموصى به حاليًا (OWASP لـPBKDF2-SHA256).
  static const int iterations = 600000;

  /// سقف أمان عند القراءة: ملف خبيث لا يجبر الجهاز على حساب لا ينتهي.
  static const int maxIterations = 2000000;
  static const int minPasswordLength = 8;
  static const String format = 'encrypted-backup';
  static const int version = 1;
  static const String _kdfName = 'pbkdf2-hmac-sha256';

  static final AesGcm _aes = AesGcm.with256bits();

  /// هل النص غلاف نسخة مشفّرة؟ (لا يفك شيئًا، يفحص الشكل فقط.)
  static bool isEncrypted(String source) {
    try {
      final d = jsonDecode(source);
      return d is Map && d['app'] == 'glowara' && d['format'] == format;
    } catch (_) {
      return false;
    }
  }

  static Uint8List _aad(int iters) => Uint8List.fromList(utf8.encode('glowara|$format|$version|$_kdfName|$iters'));

  static Future<Uint8List> _key(String password, List<int> salt, int iters) =>
      compute(_deriveKey, <Object>[password, Uint8List.fromList(salt), iters]);

  /// يشفّر [plaintext]. [kdfIterations] للاختبارات فقط.
  static Future<String> encrypt(String plaintext, String password, {int kdfIterations = iterations}) async {
    if (password.length < minPasswordLength) throw ArgumentError('password too short');
    final salt = PasswordHasher.randomBytes(16);
    final key = await _key(password, salt, kdfIterations);
    final box = await _aes.encrypt(
      utf8.encode(plaintext),
      secretKey: SecretKey(key),
      nonce: _aes.newNonce(),
      aad: _aad(kdfIterations),
    );
    return jsonEncode(<String, Object>{
      'app': 'glowara',
      'format': format,
      'version': version,
      'kdf': _kdfName,
      'iterations': kdfIterations,
      'cipher': 'aes-256-gcm',
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'ct': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  /// يفك التشفير. كلمة سر خاطئة أو ملف معدَّل → [BackupWrongPassword]؛ غلاف تالف → FormatException.
  static Future<String> decrypt(String envelope, String password) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(envelope);
    } on FormatException {
      throw const FormatException('not json');
    }
    if (decoded is! Map || decoded['format'] != format || decoded['version'] != version || decoded['kdf'] != _kdfName) {
      throw const FormatException('unsupported backup envelope');
    }
    final iters = decoded['iterations'];
    if (iters is! int || iters < 1 || iters > maxIterations) throw const FormatException('bad iterations');
    final Uint8List salt, nonce, ct, mac;
    try {
      salt = base64Decode(decoded['salt'] as String);
      nonce = base64Decode(decoded['nonce'] as String);
      ct = base64Decode(decoded['ct'] as String);
      mac = base64Decode(decoded['mac'] as String);
    } catch (_) {
      throw const FormatException('bad fields');
    }
    if (nonce.length != 12 || mac.length != 16 || salt.length < 8) throw const FormatException('bad lengths');
    final key = await _key(password, salt, iters);
    try {
      final clear = await _aes.decrypt(SecretBox(ct, nonce: nonce, mac: Mac(mac)), secretKey: SecretKey(key), aad: _aad(iters));
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      throw const BackupWrongPassword();
    }
  }
}

Uint8List _deriveKey(List<Object> args) =>
    PasswordHasher.pbkdf2(args[0] as String, args[1] as Uint8List, args[2] as int);
