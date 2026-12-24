/// مواقيت الصلاة واتجاه القبلة والتاريخ الهجري (حساب محلي دون إنترنت).
library glowara.feature.worship.prayer_times_screen;

import 'dart:async';
import 'dart:math' as math;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/services/prayer_service.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key, this.now});

  /// للاختبار: وقت ثابت بدل الساعة الحقيقية (ولا يُشغَّل المؤقّت).
  final DateTime? now;

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  bool _loaded = false;
  String _cityId = kDefaultPrayerCity;
  String _method = kDefaultPrayerMethod;
  bool _hanafi = false;
  Timer? _tick;

  static const Map<String, String> _nameKeys = <String, String>{
    'fajr': 'ptFajr',
    'sunrise': 'ptSunrise',
    'dhuhr': 'ptDhuhr',
    'asr': 'ptAsr',
    'maghrib': 'ptMaghrib',
    'isha': 'ptIsha',
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _load();
      // تحديث العدّ التنازلي كل نصف دقيقة (لا مؤقّت مع وقت ثابت في الاختبار).
      if (widget.now == null) {
        _tick = Timer.periodic(const Duration(seconds: 30), (_) {
          if (mounted) setState(() {});
        });
      }
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final s = AppState.of(context).settings;
    final city = await s.get<String>('prayer_city');
    final method = await s.get<String>('prayer_method');
    final madhab = await s.get<String>('prayer_madhab');
    if (!mounted) return;
    setState(() {
      _cityId = city ?? kDefaultPrayerCity;
      _method = kPrayerMethods.containsKey(method) ? method! : kDefaultPrayerMethod;
      _hanafi = madhab == 'hanafi';
    });
  }

  Future<void> _save() async {
    final state = AppState.of(context);
    final s = state.settings;
    await s.set('prayer_city', _cityId);
    await s.set('prayer_method', _method);
    await s.set('prayer_madhab', _hanafi ? 'hanafi' : 'shafi');
    // يعيد جدولة تذكيرات الصلاة بالمواقيت الجديدة.
    await state.setReminders(state.reminders);
  }

  String _hijriText(String locale) {
    try {
      HijriCalendar.setLocal(locale == 'ar' ? 'ar' : 'en');
      final h = HijriCalendar.now();
      return locale == 'ar' ? '${h.hDay} ${h.longMonthName} ${h.hYear} هـ' : '${h.hDay} ${h.longMonthName} ${h.hYear} AH';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final locale = AppState.of(context).locale;
    final city = prayerCityById(_cityId);
    final now = widget.now ?? DateTime.now();
    PrayerDay? day;
    NextPrayer? next;
    String? error;
    try {
      day = computePrayerDay(city: city, method: _method, hanafi: _hanafi, date: now);
      next = nextPrayer(city: city, method: _method, hanafi: _hanafi, now: now);
    } catch (e) {
      error = context.tr('ptError');
    }
    final nextId = next != null && !next.tomorrow ? next.id : null;
    final untilNext = next?.time.difference(now);
    final fmt = DateFormat('h:mm a', locale == 'ar' ? 'ar' : 'en');
    final hijri = _hijriText(locale);

    return GlowPage(
      title: context.tr('prayerTimes'),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: <Widget>[
          GlowCard(
            gradient: c.heroGradient,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  DateFormat('EEEE d MMMM yyyy', locale == 'ar' ? 'ar' : 'en').format(now),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                if (hijri.isNotEmpty)
                  Text(hijri, style: const TextStyle(color: Colors.white70, fontSize: GlowType.secondary)),
                const SizedBox(height: 12),
                if (next != null && untilNext != null)
                  Text(
                    context
                        .tr(next.tomorrow ? 'ptNextTomorrow' : 'ptNext')
                        .replaceAll('{name}', context.tr(_nameKeys[next.id]!))
                        .replaceAll('{h}', '${untilNext.inHours}')
                        .replaceAll('{m}', '${untilNext.inMinutes % 60}'),
                    key: const Key('pt-next'),
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (error != null)
            GlowCard(child: Text(error))
          else if (day != null)
            ...day.entries.map((e) {
              final isNext = e.$1 == nextId;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlowCard(
                  color: isNext ? c.primaryContainer : null,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          context.tr(_nameKeys[e.$1]!),
                          style: TextStyle(
                            fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
                            color: c.onSurface,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Text(
                        fmt.format(e.$2),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isNext ? c.primary : c.onSurface,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 4),
          GlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(context.tr('ptCityMethod'),
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.onSurface)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _cityId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('ptCity')),
                  items: kPrayerCities
                      .map((x) => DropdownMenuItem<String>(value: x.id, child: Text(locale == 'ar' ? x.nameAr : x.nameEn)))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _cityId = v);
                    _save();
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _method,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('ptMethod')),
                  items: kPrayerMethods.entries
                      .map((x) => DropdownMenuItem<String>(value: x.key, child: Text(context.tr('ptM_${x.key}'))))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _method = v);
                    _save();
                  },
                ),
                Row(
                  children: <Widget>[
                    Expanded(child: Text(context.tr('ptHanafi'))),
                    Switch(
                      key: const Key('pt-hanafi'),
                      value: _hanafi,
                      onChanged: (v) {
                        setState(() => _hanafi = v);
                        _save();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlowCard(
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 96,
                  height: 96,
                  child: CustomPaint(painter: _QiblaPainter(qiblaDegrees(city), c.primary, c.border, c.gold)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(context.tr('ptQibla'),
                          style: TextStyle(fontWeight: FontWeight.w700, color: c.onSurface)),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('ptQiblaDeg').replaceAll('{d}', qiblaDegrees(city).toStringAsFixed(0)),
                        style: TextStyle(color: c.onSurface),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('ptQiblaHow'),
                        style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.tr('ptNote'),
            style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant, height: 1.6),
          ),
        ],
      ),
    );
  }
}

/// قرص صغير: الشمال إلى الأعلى وسهم يشير إلى زاوية القبلة.
class _QiblaPainter extends CustomPainter {
  _QiblaPainter(this.degrees, this.primary, this.border, this.gold);

  final double degrees;
  final Color primary;
  final Color border;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = border,
    );
    // علامة الشمال.
    canvas.drawCircle(center.translate(0, -r), 4, Paint()..color = gold);
    final angle = degrees * math.pi / 180;
    final tip = center + Offset(math.sin(angle), -math.cos(angle)) * (r - 6);
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = primary
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(tip, 5, Paint()..color = primary);
    canvas.drawCircle(center, 4, Paint()..color = primary);
  }

  @override
  bool shouldRepaint(covariant _QiblaPainter old) => old.degrees != degrees || old.primary != primary;
}
