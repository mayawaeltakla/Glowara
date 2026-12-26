import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/services/quran_service.dart';

/// بصمة ملف القرآن المدمج كما جُلب حرفيًا من api.alquran.cloud (edition: quran-uthmani).
/// إن فشل هذا الاختبار فقد تغيّر نص القرآن في الملف. لا تُحدِّثي البصمة لتنجح الاختبارات:
/// أعيدي الملف إلى أصله، أو أعيدي جلبه بـ tool/fetch_quran.py وراجعيه بشريًا.
const String kBundledQuranSha256 = '130f96b62065de5aa93d0d2594ea42657b796cd55e7d8df66e21f3064106264f';

const List<int> kAyahCounts = <int>[
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
  112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
  54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
  14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
  29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
  11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled Quran file is byte-for-byte the verified source text', () {
    final bytes = File(BundledQuranService.assetPath).readAsBytesSync();
    expect(sha256.convert(bytes).toString(), kBundledQuranSha256);
  });

  test('all 114 surahs load with the standard ayah counts and continuous numbering', () async {
    final service = BundledQuranService();
    var global = 1;
    for (var n = 1; n <= 114; n++) {
      final r = await service.getSurah(n);
      expect(r.ok, isTrue, reason: 'surah $n');
      final s = Surah.fromApi(r.data!);
      expect(s.number, n);
      expect(s.numberOfAyahs, kAyahCounts[n - 1], reason: 'surah $n');
      expect(s.ayahs.length, kAyahCounts[n - 1], reason: 'surah $n');
      for (var i = 0; i < s.ayahs.length; i++) {
        expect(s.ayahs[i].numberInSurah, i + 1);
        expect(s.ayahs[i].number, global++);
        expect(s.ayahs[i].text.trim(), isNotEmpty);
      }
    }
    expect(global - 1, 6236);
  });

  test('it never touches the network and rejects out-of-range surahs', () async {
    var loads = 0;
    final service = BundledQuranService(loader: () async {
      loads++;
      return '{}';
    });
    final bad = await service.getSurah(0);
    expect(bad.ok, isFalse);
    expect(bad.errorType, QuranErrorType.invalidRequest);
    expect(loads, 0);
    final broken = await service.getSurah(1);
    expect(broken.ok, isFalse);
    expect(broken.errorType, QuranErrorType.invalidResponse);
  });

  test('the app uses the bundled copy by default', () {
    expect(BundledQuranService.assetPath, 'assets/quran/quran_uthmani.json');
    expect(jsonDecode(File(BundledQuranService.assetPath).readAsStringSync())['surahs'], hasLength(114));
  });
}
