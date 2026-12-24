/// موقع الجهاز التقريبي لبطاقة «الصلاة القادمة».
///
/// يُقرأ مرة واحدة عند ضغط المستخدمة على الزر فقط (لا تتبّع ولا قراءة في الخلفية).
/// تُقرَّب الإحداثيات إلى منزلتين عشريتين (نحو كيلومتر) قبل الحفظ، وتبقى على الجهاز
/// ولا تُرسل إلى أي جهة.
library glowara.services.device_location;

import 'package:geolocator/geolocator.dart';

enum LocationStatus { ok, denied, deniedForever, serviceOff, failed }

class LocationOutcome {
  const LocationOutcome(this.status, {this.lat, this.lon});

  final LocationStatus status;
  final double? lat;
  final double? lon;
}

abstract class DeviceLocator {
  Future<LocationOutcome> locate();
}

/// يقرّب إلى منزلتين عشريتين (دقة نحو كيلومتر واحد تكفي لمواقيت الصلاة).
double roundCoord(double v) => (v * 100).round() / 100;

class GeolocatorLocator implements DeviceLocator {
  const GeolocatorLocator();

  @override
  Future<LocationOutcome> locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationOutcome(LocationStatus.serviceOff);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationOutcome(LocationStatus.deniedForever);
      }
      if (permission == LocationPermission.denied) {
        return const LocationOutcome(LocationStatus.denied);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocationOutcome(LocationStatus.ok, lat: roundCoord(pos.latitude), lon: roundCoord(pos.longitude));
    } catch (_) {
      return const LocationOutcome(LocationStatus.failed);
    }
  }
}
