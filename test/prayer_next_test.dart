import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/services/prayer_service.dart';

void main() {
  final city = prayerCityById('damascus');
  final date = DateTime(2026, 12, 14, 12);
  final today = computePrayerDay(city: city, method: 'egyptian', hanafi: false, date: date);

  NextPrayer at(DateTime now) => nextPrayer(city: city, method: 'egyptian', hanafi: false, now: now);

  test('before dawn the next prayer is today\'s fajr', () {
    final n = at(today.fajr.subtract(const Duration(minutes: 30)));
    expect(n.id, 'fajr');
    expect(n.tomorrow, isFalse);
    expect(n.time, today.fajr);
  });

  test('sunrise is skipped: between fajr and dhuhr the next prayer is dhuhr', () {
    expect(at(today.fajr.add(const Duration(minutes: 5))).id, 'dhuhr');
    expect(at(today.sunrise.add(const Duration(minutes: 1))).id, 'dhuhr');
  });

  test('walks through the day in order', () {
    expect(at(today.dhuhr.add(const Duration(minutes: 1))).id, 'asr');
    expect(at(today.asr.add(const Duration(minutes: 1))).id, 'maghrib');
    expect(at(today.maghrib.add(const Duration(minutes: 1))).id, 'isha');
  });

  test('after isha it returns tomorrow\'s fajr, later than today\'s isha', () {
    final n = at(today.isha.add(const Duration(minutes: 1)));
    expect(n.id, 'fajr');
    expect(n.tomorrow, isTrue);
    expect(n.time.isAfter(today.isha), isTrue);
    expect(n.time.difference(today.fajr).inHours, inInclusiveRange(23, 25));
  });

  test('exactly at a prayer time the next one is the following prayer', () {
    expect(at(today.dhuhr).id, 'asr');
  });
}
