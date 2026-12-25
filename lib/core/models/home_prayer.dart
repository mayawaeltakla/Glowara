/// «الصلاة القادمة» في الرئيسية من موقع الجهاز التقريبي (اختياري، بموافقة المستخدمة).
///
/// تُحفظ الإحداثيات نصًا «خط العرض,خط الطول» في الإعدادات المحلية فقط. الحساب على الجهاز
/// دون إنترنت بنفس طريقة شاشة الصلاة (الطريقة والمذهب المحفوظان هناك). لا تعديل على شاشات العبادة.
library glowara.models.home_prayer;

import 'package:glowara/core/services/prayer_service.dart';

const String kPrayerLocKey = 'home_prayer_loc';

String encodePrayerLoc(double lat, double lon) => '$lat,$lon';

/// يقرأ النص المحفوظ؛ null إن كان غائبًا أو غير صالح.
({double lat, double lon})? parsePrayerLoc(String? raw) {
  if (raw == null) return null;
  final parts = raw.split(',');
  if (parts.length != 2) return null;
  final lat = double.tryParse(parts[0]);
  final lon = double.tryParse(parts[1]);
  if (lat == null || lon == null) return null;
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  return (lat: lat, lon: lon);
}

NextPrayer nextPrayerAt({
  required double lat,
  required double lon,
  required String method,
  required bool hanafi,
  required DateTime now,
}) {
  final here = PrayerCity('device', '', '', lat, lon);
  return nextPrayer(city: here, method: kPrayerMethods.containsKey(method) ? method : kDefaultPrayerMethod, hanafi: hanafi, now: now);
}

/// الصلاة القادمة للعرض في الرئيسية، مع مصدر الحساب (موقع الجهاز أو المدينة المحفوظة).
class HomePrayer {
  const HomePrayer({required this.id, required this.time, required this.cityAr, required this.cityEn, required this.gps});

  final String id;
  final DateTime time;
  final String cityAr;
  final String cityEn;
  final bool gps;
}

/// يحسب الصلاة القادمة دائمًا: من موقع الجهاز إن فُعّل، وإلا من المدينة المحفوظة في شاشة
/// الصلاة (أو الافتراضية). لا يحتاج إذنًا.
HomePrayer resolveHomePrayer({
  required ({double lat, double lon})? loc,
  required String? cityId,
  required String? method,
  required bool hanafi,
  required DateTime now,
}) {
  final m = method != null && kPrayerMethods.containsKey(method) ? method : kDefaultPrayerMethod;
  if (loc != null) {
    final np = nextPrayerAt(lat: loc.lat, lon: loc.lon, method: m, hanafi: hanafi, now: now);
    return HomePrayer(id: np.id, time: np.time, cityAr: '', cityEn: '', gps: true);
  }
  final city = kPrayerCities.firstWhere(
    (c) => c.id == cityId,
    orElse: () => kPrayerCities.firstWhere((c) => c.id == kDefaultPrayerCity),
  );
  final np = nextPrayer(city: city, method: m, hanafi: hanafi, now: now);
  return HomePrayer(id: np.id, time: np.time, cityAr: city.nameAr, cityEn: city.nameEn, gps: false);
}
