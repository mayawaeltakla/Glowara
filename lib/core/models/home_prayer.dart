/// «الصلاة القادمة» في الرئيسية من موقع الجهاز التقريبي (اختياري، بموافقة المستخدمة).
///
/// تُحفظ الإحداثيات نصًا «خط العرض,خط الطول» في الإعدادات المحلية فقط. الحساب على الجهاز
/// دون إنترنت بنفس طريقة شاشة الصلاة (الطريقة والمذهب المحفوظان هناك). لا تعديل على شاشات العبادة.
library glowara.models.home_prayer;

import 'package:glowara/core/services/prayer_service.dart';

const String kPrayerLocKey = 'home_prayer_loc';
const String kPrayerOfferHiddenKey = 'home_prayer_offer_hidden';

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
