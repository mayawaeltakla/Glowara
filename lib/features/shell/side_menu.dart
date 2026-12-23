/// قائمة جانبية تُزيح الصفحة بدل أن تركب فوقها.
///
/// - الهاتف: تخرج القائمة من حافة البداية والصفحة كلها تنزاح جانبًا (يبقى جزء منها
///   ظاهرًا، ولمسه يغلق القائمة)، مثل تطبيقات Claude وChatGPT.
/// - الشاشة العريضة: القائمة بجانب الصفحة والصفحة تضيق لتفسح لها المكان.
library glowara.feature.shell.side_menu;

import 'package:flutter/material.dart';

/// أقصى عرض للقائمة.
const double kSideMenuWidth = 312;

class GlowSideMenuLayout extends StatelessWidget {
  const GlowSideMenuLayout({
    super.key,
    required this.animation,
    required this.menu,
    required this.child,
    required this.onClose,
    required this.wide,
  });

  /// 0 مغلقة، 1 مفتوحة.
  final Animation<double> animation;
  final Widget menu;
  final Widget child;
  final VoidCallback onClose;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    final sign = direction == TextDirection.rtl ? -1.0 : 1.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = kSideMenuWidth.clamp(0, constraints.maxWidth * 0.82).toDouble();
        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = animation.value;
            final open = t > 0;
            if (wide) {
              return Row(
                children: <Widget>[
                  ClipRect(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: t,
                      child: SizedBox(width: width, child: open ? menu : null),
                    ),
                  ),
                  if (open)
                    VerticalDivider(width: 1, thickness: 1, color: Theme.of(context).dividerColor),
                  Expanded(child: child),
                ],
              );
            }
            return Stack(
              children: <Widget>[
                if (open)
                  Positioned.directional(
                    textDirection: direction,
                    start: 0,
                    top: 0,
                    bottom: 0,
                    width: width,
                    child: menu,
                  ),
                Transform.translate(
                  offset: Offset(sign * width * t, 0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      boxShadow: open
                          ? <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12 * t),
                                blurRadius: 24,
                              ),
                            ]
                          : const <BoxShadow>[],
                    ),
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(child: child),
                        if (open)
                          Positioned.fill(
                            child: GestureDetector(
                              key: const Key('side-menu-scrim'),
                              behavior: HitTestBehavior.opaque,
                              onTap: onClose,
                              child: const SizedBox.expand(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
