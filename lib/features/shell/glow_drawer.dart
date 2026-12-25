/// القائمة المنسدلة: بحث، التبويبات الخمسة، ثم كل المجالات قابلة للفتح والطي.
library glowara.feature.shell.drawer;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/navigation/glow_nav.dart';
import 'package:glowara/core/services/assistant_client.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/theme/glow_domains.dart';
import 'package:glowara/features/explore/explore_screen.dart';
import 'package:glowara/features/search/search_screen.dart';
import 'package:go_router/go_router.dart';

class GlowDrawer extends StatelessWidget {
  const GlowDrawer({
    super.key,
    required this.index,
    required this.onSelectTab,
    required this.tabs,
    required this.onClose,
  });

  final int index;
  final ValueChanged<int> onSelectTab;
  final List<GlowDomain> tabs;

  /// يغلق القائمة (تُستدعى قبل فتح أي وجهة).
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final router = GoRouter.of(context);
    void closeThen(VoidCallback action) {
      onClose();
      action();
    }

    void openPath(String route) => closeThen(() {
          if (isTabRoute(route)) {
            router.go(route);
          } else {
            router.push(route);
          }
        });

    final groups = exploreGroups(assistant: AssistantClient.available);
    return Material(
      key: const Key('glow-drawer'),
      color: c.surface,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(GlowSpace.lg),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: GlowSpace.sm,
                vertical: GlowSpace.md,
              ),
              child: Text(
                'Glowara',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: c.primary,
                ),
              ),
            ),
            SearchEntryBar(onOpen: () => openPath('/search')),
            const SizedBox(height: GlowSpace.sm),
            // الصلاة أهم ما في التطبيق: مدخل ثابت في أعلى القائمة.
            InkWell(
              key: const Key('drawer-prayer'),
              borderRadius: BorderRadius.circular(GlowRadius.md),
              onTap: () => openPath('/prayer-times'),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: GlowSpace.md),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.mosque_outlined, size: 22, color: c.gold),
                      const SizedBox(width: GlowSpace.md),
                      Expanded(
                        child: Text(
                          context.tr('prDrawer'),
                          style: TextStyle(
                            fontSize: GlowType.rowTitle,
                            fontWeight: FontWeight.w800,
                            color: c.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: GlowSpace.sm),
            for (var i = 0; i < tabs.length; i++)
              _DrawerTab(
                key: Key('drawer-tab-$i'),
                domain: tabs[i],
                selected: i == index,
                onTap: () => closeThen(() => onSelectTab(i)),
              ),
            const SizedBox(height: GlowSpace.sm),
            Divider(color: c.border),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: Column(
                children: <Widget>[
                  for (final g in groups)
                    ExpansionTile(
                      key: Key('drawer-group-${g.domain.name}'),
                      tilePadding: const EdgeInsets.symmetric(horizontal: GlowSpace.md),
                      childrenPadding: EdgeInsets.zero,
                      leading: Icon(g.domain.icon, size: 22, color: c.onSurfaceVariant),
                      title: Text(
                        context.tr(g.domain.labelKey),
                        style: TextStyle(
                          fontSize: GlowType.rowTitle,
                          fontWeight: FontWeight.w700,
                          color: c.onSurface,
                        ),
                      ),
                      children: <Widget>[
                        for (final e in g.entries)
                          ListTile(
                            key: Key('drawer-${e.route}'),
                            dense: true,
                            minVerticalPadding: GlowSpace.md,
                            contentPadding: const EdgeInsetsDirectional.only(
                              start: GlowSpace.xxl + GlowSpace.sm,
                              end: GlowSpace.md,
                            ),
                            leading: Icon(e.icon, size: 20, color: c.onSurfaceVariant),
                            title: Text(
                              context.tr(e.titleKey),
                              style: TextStyle(fontSize: GlowType.secondary + 1, color: c.onSurface),
                            ),
                            onTap: () => openPath(e.route),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerTab extends StatelessWidget {
  const _DrawerTab({
    super.key,
    required this.domain,
    required this.selected,
    required this.onTap,
  });

  final GlowDomain domain;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final color = selected ? c.primary : c.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: GlowSpace.xs),
      child: Material(
        color: selected ? c.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(GlowRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(GlowRadius.md),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: GlowSpace.md),
              child: Row(
                children: <Widget>[
                  Icon(selected ? domain.selectedIcon : domain.icon, size: 22, color: color),
                  const SizedBox(width: GlowSpace.md),
                  Expanded(
                    child: Text(
                      context.tr(domain.labelKey),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: GlowType.rowTitle,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? c.primary : c.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
