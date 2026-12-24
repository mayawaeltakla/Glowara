/// عناصر واجهة مشتركة بهوية Glowara.
library glowara.widgets;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/navigation/shell_menu.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/theme/glow_domains.dart';

/// صفحة فرعية موحّدة (AppBar + محتوى).
class GlowPage extends StatelessWidget {
  const GlowPage({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.fab,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24),
  });

  final String title;
  final Widget child;
  final List<Widget>? actions;
  final Widget? fab;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final theme = Theme.of(context);
    final canPop = Navigator.of(context).canPop();
    final hasMenu = !canPop && ShellMenu.maybeOf(context) != null;
    // أزرار دائرية ناعمة بنفس لغة الشاشة الرئيسية.
    final roundButtons = IconButtonThemeData(
      style: IconButton.styleFrom(
        backgroundColor: c.surface,
        foregroundColor: c.primary,
        side: BorderSide(color: c.border),
        minimumSize: const Size(44, 44),
      ),
    );
    return Scaffold(
      backgroundColor: c.scaffold,
      appBar: AppBar(
        toolbarHeight: 68,
        automaticallyImplyLeading: false,
        leadingWidth: (canPop || hasMenu) ? 64 : 0,
        leading: canPop
            ? Padding(
                padding: const EdgeInsetsDirectional.only(start: 16),
                child: Theme(
                  data: theme.copyWith(iconButtonTheme: roundButtons),
                  child: IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  ),
                ),
              )
            : hasMenu
                ? const Padding(
                    padding: EdgeInsetsDirectional.only(start: 16),
                    child: ShellMenuButton(),
                  )
                : null,
        titleSpacing: (canPop || hasMenu) ? 4 : 20,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: c.onSurface,
          ),
        ),
        backgroundColor: c.scaffold,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        actions: actions == null
            ? null
            : <Widget>[
                Theme(
                  data: theme.copyWith(iconButtonTheme: roundButtons),
                  child: Row(children: actions!),
                ),
                const SizedBox(width: 12),
              ],
      ),
      floatingActionButton: fab,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// بطاقة سطحية موحّدة.
class GlowCard extends StatelessWidget {
  const GlowCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.gradient,
    this.margin,
    this.radius = GlowRadius.card,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final EdgeInsets? margin;

  /// نصف قطر الزوايا (24 افتراضيًا؛ 28–32 للبطاقات الكبيرة).
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final card = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? c.surface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.border.withValues(alpha: 0.8)),
        // ظل موف واسع وناعم بدل الظل القاسي.
        boxShadow: <BoxShadow>[
          BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, 8)),
        ],
      ),
      child: child,
    );
    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(radius),
      onTap: onTap,
      child: card,
    );
  }
}

/// عنوان قسم مع إجراء اختياري.
class GlowSectionTitle extends StatelessWidget {
  const GlowSectionTitle({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.icon,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Row(
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 18, color: c.primary),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: c.onSurface,
                  ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: TextButton(
                onPressed: onAction,
                child: Text(
                  actionLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// حالة فارغة واضحة.
class GlowEmptyState extends StatelessWidget {
  const GlowEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: c.primaryContainer,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 32, color: c.primary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (subtitle != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(color: c.onSurfaceVariant, height: 1.5),
              ),
            ],
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: 16),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// مربع إحصائية صغير.
class GlowStatTile extends StatelessWidget {
  const GlowStatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.accent,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final color = accent ?? c.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border.withValues(alpha: 0.8)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: c.shadow, blurRadius: 20, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (icon != null)
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 15, color: color),
                ),
              if (icon != null) const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: GlowType.caption, color: c.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.onSurface),
          ),
        ],
      ),
    );
  }
}

/// شريط تقدم أنيق.
class GlowProgress extends StatelessWidget {
  const GlowProgress({super.key, required this.value, this.height = 8, this.color});

  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0).toDouble(),
        minHeight: height,
        backgroundColor: c.primaryContainer,
        valueColor: AlwaysStoppedAnimation<Color>(color ?? c.primary),
      ),
    );
  }
}

/// زر اختيار سريع (chip).
class GlowChoiceChip extends StatelessWidget {
  const GlowChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.primary : c.surfaceAlt,
          borderRadius: BorderRadius.circular(GlowRadius.pill),
          border: Border.all(color: selected ? c.primary : c.border),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: c.primary.withValues(alpha: 0.30),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 15, color: selected ? c.onPrimary : c.onSurfaceVariant),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: GlowType.secondary,
                fontWeight: FontWeight.w600,
                color: selected ? c.onPrimary : c.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// حوار تأكيد.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String? confirmLabel,
}) async {
  final l10n = context.l10n;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel ?? l10n.delete),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// حوار إدخال نص واحد.
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  String? initialValue,
  String? hint,
  int maxLines = 1,
}) async {
  final controller = TextEditingController(text: initialValue ?? '');
  final l10n = context.l10n;
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: maxLines,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(null),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(controller.text.trim()),
          child: Text(l10n.save),
        ),
      ],
    ),
  );
  return result;
}

/// رسالة خطأ بسيطة.
class GlowErrorView extends StatelessWidget {
  const GlowErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.cloud_off, size: 44, color: c.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant)),
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: Text(l10n.tryAgain)),
            ],
          ],
        ),
      ),
    );
  }
}

/// شريط تقدم مع نص ونسبة.
class GlowLabeledProgress extends StatelessWidget {
  const GlowLabeledProgress({
    super.key,
    required this.label,
    required this.value,
    this.trailing,
  });

  final String label;
  final double value;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(label, style: TextStyle(fontSize: GlowType.secondary, color: c.onSurface)),
            ),
            Text(
              trailing ?? '${(value * 100).round()}%',
              style: TextStyle(fontSize: GlowType.caption, fontWeight: FontWeight.w700, color: c.primary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        GlowProgress(value: value),
      ],
    );
  }
}

/// شعار غلوارا داخل مربع مدوّر بتوهّج وردي/ذهبي ناعم (شاشة الترحيب).
class GlowEmblem extends StatelessWidget {
  const GlowEmblem({super.key, this.size = 132});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final radius = BorderRadius.circular(size * 0.27);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: <BoxShadow>[
          BoxShadow(color: c.blush.withValues(alpha: 0.55), blurRadius: 44, spreadRadius: 4),
          BoxShadow(
            color: c.gold.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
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
                  fontSize: size * 0.4,
                  fontWeight: FontWeight.w800,
                  color: c.onPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// شارة أيقونة مستديرة الزوايا بنبرة لون من اللوحة الحالية.
class GlowIconBadge extends StatelessWidget {
  const GlowIconBadge({
    super.key,
    required this.icon,
    this.tone,
    this.size = 40,
  });

  final IconData icon;

  /// لون النبرة؛ الافتراضي اللون الأساسي للوحة.
  final Color? tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final colors = glowBadgeColors(c, tone ?? c.primary);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      alignment: Alignment.center,
      child: ExcludeSemantics(
        child: Icon(icon, color: colors.foreground, size: size * 0.5),
      ),
    );
  }
}

/// صف قائمة موحّد: شارة أيقونة + عنوان + وصف + سهم. ارتفاع لمس لا يقل عن 56.
class GlowListRow extends StatelessWidget {
  const GlowListRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.tone,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? tone;

  /// بديل السهم الافتراضي (مثلًا مفتاح تبديل).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GlowSpace.lg,
          vertical: GlowSpace.md,
        ),
        child: Row(
          children: <Widget>[
            GlowIconBadge(icon: icon, tone: tone),
            const SizedBox(width: GlowSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: GlowType.rowTitle,
                      fontWeight: FontWeight.w700,
                      color: c.onSurface,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: GlowType.secondary,
                        color: c.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null) ...<Widget>[
              const SizedBox(width: GlowSpace.sm),
              Icon(Icons.chevron_right, color: c.onSurfaceVariant, size: 22),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// بطاقة تجمع عدّة صفوف بفواصل رفيعة (مجموعة واحدة).
class GlowGroupCard extends StatelessWidget {
  const GlowGroupCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final radius = BorderRadius.circular(GlowRadius.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: <BoxShadow>[
          BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, 8)),
        ],
      ),
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: c.border.withValues(alpha: 0.8)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var i = 0; i < children.length; i++) ...<Widget>[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: GlowSpace.lg + 40 + GlowSpace.md,
                  color: c.border.withValues(alpha: 0.6),
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// رأس مجموعة: أيقونة المجال + اسمه + وصف قصير اختياري.
class GlowGroupHeader extends StatelessWidget {
  const GlowGroupHeader({
    super.key,
    required this.domain,
    this.note,
  });

  final GlowDomain domain;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final colors = glowBadgeColors(c, domain.tone(c));
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GlowSpace.xs,
        GlowSpace.xl,
        GlowSpace.xs,
        GlowSpace.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            child: Row(
              children: <Widget>[
                Icon(domain.icon, size: 18, color: colors.foreground),
                const SizedBox(width: GlowSpace.sm),
                Expanded(
                  child: Text(
                    context.tr(domain.labelKey),
                    style: TextStyle(
                      fontSize: GlowType.groupTitle,
                      fontWeight: FontWeight.w800,
                      color: c.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (note != null && note!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              note!,
              style: TextStyle(
                fontSize: GlowType.caption,
                color: c.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
