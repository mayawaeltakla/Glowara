/// شاشة البداية القصيرة: أيقونة Glowara واسمها، ثم انتقال ناعم إلى التطبيق.
///
/// تظهر فور تشغيل التطبيق (قبل تهيئة قاعدة البيانات) على الهاتف والويب، ولا تقل مدّتها
/// عن [kSplashMinDuration] حتى لا تومض ثم تختفي. لا تقرأ أي بيانات للمستخدمة.
library glowara.widgets.splash;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:glowara/core/theme/glow_theme.dart';

/// أقل مدّة تبقى فيها الشاشة (قصيرة عمدًا).
const Duration kSplashMinDuration = Duration(milliseconds: 1000);

/// مدّة الانتقال من الشاشة إلى التطبيق.
const Duration kSplashFade = Duration(milliseconds: 350);

/// الألوان من لوحة «Serene Glow» الافتراضية نهارًا وليلًا حسب جهاز المستخدمة،
/// لأن إعداداتها لم تُقرأ بعد في هذه اللحظة. نفس ألوان شاشة الويب الأولى.
GlowColors _splashColors() {
  final palette = GlowThemes.all.firstWhere(
    (p) => p.id == 'serene',
    orElse: () => GlowThemes.all.first,
  );
  final dark = ui.PlatformDispatcher.instance.platformBrightness == Brightness.dark;
  return dark ? palette.dark : palette.light;
}

class GlowSplash extends StatelessWidget {
  const GlowSplash({super.key});

  @override
  Widget build(BuildContext context) {
    final c = _splashColors();
    final reduce = ui.PlatformDispatcher.instance.accessibilityFeatures.disableAnimations;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: c.gold.withValues(alpha: 0.28),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: Image.asset(
              'assets/images/glowara_logo.png',
              fit: BoxFit.cover,
              semanticLabel: 'Glowara',
              errorBuilder: (context, error, stackTrace) => DecoratedBox(
                decoration: BoxDecoration(gradient: c.heroGradient),
                child: Center(
                  child: Text(
                    'G',
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w800,
                      color: c.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Glowara',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: c.primary,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
    return ColoredBox(
      key: const Key('glow-splash'),
      color: c.scaffold,
      child: Center(
        child: reduce
            ? content
            : TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
                ),
                child: content,
              ),
      ),
    );
  }
}

/// يعرض [GlowSplash] فورًا ريثما تكتمل [init] (وبحد أدنى [minDuration])، ثم يظهر
/// ما أنتجته [init] بانتقال ناعم.
class GlowBootstrap extends StatefulWidget {
  const GlowBootstrap({
    super.key,
    required this.init,
    this.minDuration = kSplashMinDuration,
  });

  final Future<Widget> Function() init;
  final Duration minDuration;

  @override
  State<GlowBootstrap> createState() => _GlowBootstrapState();
}

class _GlowBootstrapState extends State<GlowBootstrap> {
  Widget? _app;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final minimum = Future<void>.delayed(widget.minDuration);
    final app = await widget.init();
    await minimum;
    if (mounted) setState(() => _app = app);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedSwitcher(
        duration: kSplashFade,
        child: _app ?? const GlowSplash(key: ValueKey<String>('splash')),
      ),
    );
  }
}
