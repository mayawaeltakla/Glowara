/// رموز التصميم المشتركة: سلّم المسافات، ومجالات التطبيق (اسم + أيقونة + نبرة لون).
///
/// المجالات طريقة تنظيم وعرض فقط؛ لا تربط بيانات ولا تغيّر أي مسار.
library glowara.theme.domains;

import 'package:flutter/material.dart';
import 'package:glowara/core/theme/glow_theme.dart';

/// سلّم مسافات واحد (بدل الأرقام الحرفية في كل شاشة).
class GlowSpace {
  GlowSpace._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// أحجام الخط المسمّاة لعناصر القوائم والتسميات (للمكونات الجديدة).
class GlowType {
  GlowType._();

  /// نص مصغّر جداً (تلميحات، أرقام صغيرة).
  static const double micro = 11;

  /// تسمية صغيرة (تبويب سفلي، شارات).
  static const double caption = 12;

  /// نص ثانوي تحت العنوان.
  static const double secondary = 13;

  /// عنوان صف في قائمة.
  static const double rowTitle = 15;

  /// رأس مجموعة.
  static const double groupTitle = 14;
}

/// مجالات التطبيق. الخمسة الأولى هي التبويبات؛ البقية مجموعات داخل «استكشاف».
enum GlowDomain {
  today,
  worship,
  plan,
  care,
  explore,
  private,
  learn,
  review,
  app,
}

extension GlowDomainStyle on GlowDomain {
  /// مفتاح النص (يُستعمل اسمًا للتبويب ولرأس المجموعة).
  String get labelKey => switch (this) {
        GlowDomain.today => 'domToday',
        GlowDomain.worship => 'domWorship',
        GlowDomain.plan => 'domPlan',
        GlowDomain.care => 'domCare',
        GlowDomain.explore => 'domExplore',
        GlowDomain.private => 'domPrivate',
        GlowDomain.learn => 'domLearn',
        GlowDomain.review => 'domReview',
        GlowDomain.app => 'domApp',
      };

  /// أيقونة المجال (لا تتكرر مع أيقونة أي ميزة).
  IconData get icon => switch (this) {
        GlowDomain.today => Icons.wb_sunny_outlined,
        GlowDomain.worship => Icons.mosque_outlined,
        GlowDomain.plan => Icons.task_alt,
        GlowDomain.care => Icons.spa_outlined,
        GlowDomain.explore => Icons.grid_view_rounded,
        GlowDomain.private => Icons.lock_outline,
        GlowDomain.learn => Icons.school_outlined,
        GlowDomain.review => Icons.query_stats,
        GlowDomain.app => Icons.tune,
      };

  /// الأيقونة عند اختيار التبويب.
  IconData get selectedIcon => switch (this) {
        GlowDomain.today => Icons.wb_sunny,
        GlowDomain.worship => Icons.mosque,
        GlowDomain.plan => Icons.task_alt,
        GlowDomain.care => Icons.spa,
        GlowDomain.explore => Icons.grid_view_rounded,
        _ => icon,
      };

  /// لون النبرة من اللوحة الحالية (يعمل مع اللوحات الأربع نهارًا وليلًا).
  Color tone(GlowColors c) => switch (this) {
        GlowDomain.today => c.gold,
        GlowDomain.worship => c.primary,
        GlowDomain.plan => c.gold,
        GlowDomain.care => c.blush,
        GlowDomain.explore => c.primary,
        GlowDomain.private => c.lilac,
        GlowDomain.learn => c.success,
        GlowDomain.review => c.primary,
        GlowDomain.app => c.onSurfaceVariant,
      };
}

/// خلفية الشارة ولون أيقونتها من نبرة واحدة، بتباين مقبول في كل لوحة.
({Color background, Color foreground}) glowBadgeColors(GlowColors c, Color tone) {
  return (
    background: tone.withValues(alpha: 0.2),
    foreground: Color.lerp(tone, c.onSurface, 0.45)!,
  );
}
