import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:google_fonts/google_fonts.dart';

const _tajawal = <String>['ExtraLight', 'Light', 'Regular', 'Medium', 'Bold', 'ExtraBold', 'Black'];
const _jakarta = <String>['ExtraLight', 'Light', 'Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('both app fonts are bundled in every weight the theme can ask for, with their licences', () async {
    for (final w in _tajawal) {
      final data = await rootBundle.load('assets/google_fonts/Tajawal-$w.ttf');
      expect(data.lengthInBytes, greaterThan(10000), reason: 'Tajawal-$w');
    }
    for (final w in _jakarta) {
      final data = await rootBundle.load('assets/google_fonts/PlusJakartaSans-$w.ttf');
      expect(data.lengthInBytes, greaterThan(10000), reason: 'PlusJakartaSans-$w');
    }
    for (final f in <String>['OFL-Tajawal.txt', 'OFL-PlusJakartaSans.txt']) {
      final text = await rootBundle.loadString('assets/google_fonts/$f');
      expect(text, contains('SIL OPEN FONT LICENSE'), reason: f);
    }
  });

  test('configureFonts turns off runtime fetching so the app never contacts Google Fonts', () {
    GoogleFonts.config.allowRuntimeFetching = true;
    configureFonts();
    expect(GoogleFonts.config.allowRuntimeFetching, isFalse);
  });
}
