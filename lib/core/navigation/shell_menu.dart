/// زر القائمة المنسدلة (☰) المشترك: تتيحه القوقعة للتبويبات لتفتح القائمة الجانبية.
library glowara.navigation.shell_menu;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/theme/app_theme.dart';

/// تضعه القوقعة فوق التبويبات؛ خارج القوقعة لا يوجد فلا يظهر الزر.
class ShellMenu extends InheritedWidget {
  const ShellMenu({
    super.key,
    required this.toggle,
    required this.close,
    required this.isOpen,
    required super.child,
  });

  /// يفتح القائمة إن كانت مغلقة ويغلقها إن كانت مفتوحة.
  final VoidCallback toggle;
  final VoidCallback close;
  final bool Function() isOpen;

  static ShellMenu? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellMenu>();

  @override
  bool updateShouldNotify(ShellMenu oldWidget) => false;
}

/// زر ☰ دائري بنفس لغة أزرار الشاشات. لا يظهر خارج القوقعة.
class ShellMenuButton extends StatelessWidget {
  const ShellMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    final menu = ShellMenu.maybeOf(context);
    if (menu == null) return const SizedBox.shrink();
    final c = context.glowColors;
    return IconButton(
      key: const Key('shell-menu'),
      onPressed: menu.toggle,
      icon: const Icon(Icons.menu, size: 22),
      tooltip: context.tr('menuOpen'),
      style: IconButton.styleFrom(
        backgroundColor: c.surface,
        foregroundColor: c.primary,
        side: BorderSide(color: c.border),
        minimumSize: const Size(44, 44),
      ),
    );
  }
}
