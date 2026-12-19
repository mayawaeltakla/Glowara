/// شاشة "المزيد": مدخل لكل أقسام التطبيق.
library glowara.feature.more;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/services/assistant_client.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:go_router/go_router.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.glowColors;
    final state = AppState.of(context);

    final sections = <_MoreEntry>[
      _MoreEntry(
        icon: Icons.calendar_month,
        title: context.tr('calendarTitle'),
        subtitle: context.tr('calSubtitle'),
        route: '/calendar',
      ),
      _MoreEntry(
        icon: Icons.self_improvement,
        title: context.tr('wkTitle'),
        subtitle: context.tr('wkSubtitle'),
        route: '/weekly-reset',
      ),
      _MoreEntry(
        icon: Icons.dashboard_outlined,
        title: context.tr('dbTitle'),
        subtitle: context.tr('dbSubtitle'),
        route: '/dashboard',
      ),
      if (AssistantClient.available)
        _MoreEntry(
          icon: Icons.auto_awesome_outlined,
          title: context.tr('asTitle'),
          subtitle: context.tr('asSubtitle'),
          route: '/assistant',
        ),
      _MoreEntry(
        icon: Icons.spa_outlined,
        title: context.tr('moTitle'),
        subtitle: context.tr('moSubtitle'),
        route: '/moment',
      ),
      _MoreEntry(
        icon: Icons.insights_outlined,
        title: context.tr('inTitle'),
        subtitle: context.tr('inSubtitle'),
        route: '/insights',
      ),
      _MoreEntry(
        icon: Icons.mail_outline,
        title: context.tr('cnTitle'),
        subtitle: context.tr('cnSubtitle'),
        route: '/corner',
      ),
      _MoreEntry(
        icon: Icons.favorite_border,
        title: context.tr('cyTitle'),
        subtitle: context.tr('cySubtitle'),
        route: '/cycle',
      ),
      _MoreEntry(
        icon: Icons.event_note_outlined,
        title: context.tr('yrTitle'),
        subtitle: context.tr('yrSubtitle'),
        route: '/year-review',
      ),
      _MoreEntry(
        icon: Icons.nightlight_outlined,
        title: context.tr('rqTitle'),
        subtitle: context.tr('rqSubtitle'),
        route: '/ramadan',
      ),
      _MoreEntry(
        icon: Icons.route_outlined,
        title: context.tr('pgTitle'),
        subtitle: context.tr('pgSubtitle'),
        route: '/programs',
      ),
      _MoreEntry(
        icon: Icons.spa_outlined,
        title: context.tr('hdTitle'),
        subtitle: context.tr('hdSubtitle'),
        route: '/hard-day',
      ),
      _MoreEntry(
        icon: Icons.flag_outlined,
        title: context.tr('chTitle'),
        subtitle: context.tr('chSubtitle'),
        route: '/challenges',
      ),
      _MoreEntry(
        icon: Icons.menu_book_outlined,
        title: context.tr('rcTitle'),
        subtitle: context.tr('rcSubtitle'),
        route: '/recipes',
      ),
      _MoreEntry(
        icon: Icons.dashboard_customize_outlined,
        title: context.tr('vbTitle'),
        subtitle: context.tr('vbSubtitle'),
        route: '/vision',
      ),
      _MoreEntry(
        icon: Icons.event_available_outlined,
        title: context.tr('apTitle'),
        subtitle: context.tr('apSubtitle'),
        route: '/appointments',
      ),
      _MoreEntry(
        icon: Icons.lightbulb_outline,
        title: context.tr('sgTitle'),
        subtitle: context.tr('sgNote'),
        route: '/suggest',
      ),
      _MoreEntry(
        icon: Icons.auto_awesome_outlined,
        title: context.tr('drTitle'),
        subtitle: context.tr('drSubtitle'),
        route: '/dreams',
      ),
      _MoreEntry(
        icon: Icons.local_library_outlined,
        title: context.tr('lbTitle'),
        subtitle: context.tr('lbSubtitle'),
        route: '/library',
      ),
      _MoreEntry(
        icon: Icons.checklist,
        title: context.tr('rtTitle'),
        subtitle: context.tr('rtSubtitle'),
        route: '/routines',
      ),
      _MoreEntry(
        icon: Icons.restaurant_menu,
        title: context.tr('ntTitle'),
        subtitle: context.tr('ntSubtitle'),
        route: '/nutrition',
      ),
      _MoreEntry(
        icon: Icons.school_outlined,
        title: context.tr('acTitle'),
        subtitle: context.tr('acSubtitle'),
        route: '/academy',
      ),
      _MoreEntry(
        icon: Icons.emoji_events_outlined,
        title: context.tr('msTitle'),
        subtitle: context.tr('msSubtitle'),
        route: '/milestones',
      ),
      _MoreEntry(
        icon: Icons.menu_book,
        title: context.tr('sectionStudy'),
        subtitle: context.tr('studyProgress'),
        route: '/study',
      ),
      _MoreEntry(
        icon: Icons.spa,
        title: context.tr('sectionCare'),
        subtitle: context.tr('morningRoutine'),
        route: '/care',
      ),
      _MoreEntry(
        icon: Icons.water_drop,
        title: context.tr('sectionHealth'),
        subtitle: context.tr('waterTitle'),
        route: '/health',
      ),
      _MoreEntry(
        icon: Icons.edit_note,
        title: context.tr('sectionJournal'),
        subtitle: context.tr('myJournals'),
        route: '/journal',
      ),
      _MoreEntry(
        icon: Icons.translate,
        title: context.tr('sectionLanguage'),
        subtitle: context.tr('decks'),
        route: '/language',
      ),
      _MoreEntry(
        icon: Icons.insights,
        title: context.tr('sectionProgress'),
        subtitle: context.tr('achievementRate'),
        route: '/progress',
      ),
      _MoreEntry(
        icon: Icons.emoji_objects,
        title: context.tr('sectionHabits'),
        subtitle: context.tr('todayHabits'),
        route: '/habits',
      ),
      _MoreEntry(
        icon: Icons.settings,
        title: context.tr('sectionSettings'),
        subtitle: context.tr('appearance'),
        route: '/settings',
      ),
    ];

    return Scaffold(
      backgroundColor: c.scaffold,
      appBar: AppBar(
        title: Text(l10n.more),
        backgroundColor: c.scaffold,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: <Widget>[
            GlowCard(
              gradient: c.heroGradient,
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: Colors.white24,
                    child: Text(
                      (state.user?.displayName?.trim().isNotEmpty ?? false)
                          ? state.user!.displayName!.trim().substring(0, 1)
                          : 'G',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          state.user?.displayName ?? l10n.welcome,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          state.user?.email ?? '',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => context.push('/settings'),
                    icon: const Icon(Icons.settings, color: Colors.white),
                    tooltip: context.tr('sectionSettings'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              context.tr('moreSub'),
              style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: sections.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.25,
              ),
              itemBuilder: (context, index) {
                final entry = sections[index];
                return GlowCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => context.push(entry.route),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Icon(entry.icon, color: c.primary, size: 20),
                      ),
                      const Spacer(),
                      Text(
                        entry.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: c.onSurface,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        entry.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.onSurfaceVariant, fontSize: 11),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreEntry {
  const _MoreEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String route;
}
