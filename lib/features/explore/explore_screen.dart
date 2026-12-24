/// «استكشاف»: مدخل منظّم لكل أقسام التطبيق، مجمّعة حسب المجال.
///
/// تنظيم وعرض فقط: لا تُدمج بيانات ولا تتغيّر مسارات. كل ميزة كانت في «المزيد»
/// ما زالت هنا مرة واحدة، والتبويبات (المهام/العبادات/العناية) تُفتح كتبويبات.
library glowara.feature.explore;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/navigation/glow_nav.dart';
import 'package:glowara/core/services/assistant_client.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/theme/glow_domains.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:glowara/features/search/search_screen.dart';
import 'package:go_router/go_router.dart';

/// ميزة واحدة في «استكشاف».
class ExploreEntry {
  const ExploreEntry({
    required this.icon,
    required this.titleKey,
    required this.route,
    this.subtitleKey,
  });

  final IconData icon;
  final String titleKey;
  final String? subtitleKey;
  final String route;
}

/// مجموعة ميزات تحت مجال واحد.
class ExploreGroup {
  const ExploreGroup(this.domain, this.entries, {this.noteKey});

  final GlowDomain domain;
  final List<ExploreEntry> entries;
  final String? noteKey;
}

/// شاشات «مراجعاتي»: تُفتح من صفحة المراجعات (وتبقى قابلة للبحث).
const List<ExploreEntry> kReviewEntries = <ExploreEntry>[
        ExploreEntry(
          icon: Icons.trending_up,
          titleKey: 'sectionProgress',
          subtitleKey: 'achievementRate',
          route: '/progress',
        ),
        ExploreEntry(
          icon: Icons.space_dashboard_outlined,
          titleKey: 'dbTitle',
          subtitleKey: 'dbSubtitle',
          route: '/dashboard',
        ),
        ExploreEntry(
          icon: Icons.insights_outlined,
          titleKey: 'inTitle',
          subtitleKey: 'inSubtitle',
          route: '/insights',
        ),
        ExploreEntry(
          icon: Icons.emoji_events_outlined,
          titleKey: 'msTitle',
          subtitleKey: 'msSubtitle',
          route: '/milestones',
        ),
        ExploreEntry(
          icon: Icons.view_week_outlined,
          titleKey: 'wkTitle',
          subtitleKey: 'wkSubtitle',
          route: '/weekly-reset',
        ),
        ExploreEntry(
          icon: Icons.event_note_outlined,
          titleKey: 'yrTitle',
          subtitleKey: 'yrSubtitle',
          route: '/year-review',
        ),
      ];

/// مجموعات «استكشاف». المساعد يظهر فقط حين يكون متاحًا في هذا البناء.
List<ExploreGroup> exploreGroups({required bool assistant}) => <ExploreGroup>[
      const ExploreGroup(GlowDomain.worship, <ExploreEntry>[
        ExploreEntry(
          icon: Icons.book_outlined,
          titleKey: 'quranReading',
          route: '/quran',
        ),
        ExploreEntry(
          icon: Icons.nightlight_outlined,
          titleKey: 'rqTitle',
          subtitleKey: 'rqSubtitle',
          route: '/ramadan',
        ),
      ]),
      const ExploreGroup(GlowDomain.plan, <ExploreEntry>[
        ExploreEntry(
          icon: Icons.calendar_month,
          titleKey: 'calendarTitle',
          subtitleKey: 'calSubtitle',
          route: '/calendar',
        ),
        ExploreEntry(
          icon: Icons.event_available_outlined,
          titleKey: 'apTitle',
          subtitleKey: 'apSubtitle',
          route: '/appointments',
        ),
        ExploreEntry(
          icon: Icons.emoji_objects,
          titleKey: 'sectionHabits',
          subtitleKey: 'todayHabits',
          route: '/habits',
        ),
        ExploreEntry(
          icon: Icons.checklist,
          titleKey: 'rtTitle',
          subtitleKey: 'rtSubtitle',
          route: '/routines',
        ),
        ExploreEntry(
          icon: Icons.route_outlined,
          titleKey: 'pgTitle',
          subtitleKey: 'pgSubtitle',
          route: '/programs',
        ),
        ExploreEntry(
          icon: Icons.flag_outlined,
          titleKey: 'chTitle',
          subtitleKey: 'chSubtitle',
          route: '/challenges',
        ),
        ExploreEntry(
          icon: Icons.dashboard_customize_outlined,
          titleKey: 'vbTitle',
          subtitleKey: 'vbSubtitle',
          route: '/vision',
        ),
        ExploreEntry(
          icon: Icons.nights_stay_outlined,
          titleKey: 'drTitle',
          subtitleKey: 'drSubtitle',
          route: '/dreams',
        ),
      ]),
      const ExploreGroup(GlowDomain.care, <ExploreEntry>[
        ExploreEntry(
          icon: Icons.spa,
          titleKey: 'sectionCare',
          subtitleKey: 'morningRoutine',
          route: '/care',
        ),
        ExploreEntry(
          icon: Icons.water_drop,
          titleKey: 'sectionHealth',
          subtitleKey: 'waterTitle',
          route: '/health',
        ),
        ExploreEntry(
          icon: Icons.restaurant_menu,
          titleKey: 'ntTitle',
          subtitleKey: 'ntSubtitle',
          route: '/nutrition',
        ),
        ExploreEntry(
          icon: Icons.menu_book_outlined,
          titleKey: 'rcTitle',
          subtitleKey: 'rcSubtitle',
          route: '/recipes',
        ),
      ]),
      const ExploreGroup(
        GlowDomain.private,
        <ExploreEntry>[
          ExploreEntry(
            icon: Icons.edit_note,
            titleKey: 'sectionJournal',
            subtitleKey: 'myJournals',
            route: '/journal',
          ),
          ExploreEntry(
            icon: Icons.mail_outline,
            titleKey: 'cnTitle',
            subtitleKey: 'cnSubtitle',
            route: '/corner',
          ),
          ExploreEntry(
            icon: Icons.self_improvement,
            titleKey: 'moTitle',
            subtitleKey: 'moSubtitle',
            route: '/moment',
          ),
          ExploreEntry(
            icon: Icons.volunteer_activism_outlined,
            titleKey: 'hdTitle',
            subtitleKey: 'hdSubtitle',
            route: '/hard-day',
          ),
          ExploreEntry(
            icon: Icons.favorite_border,
            titleKey: 'cyTitle',
            subtitleKey: 'cySubtitle',
            route: '/cycle',
          ),
        ],
        noteKey: 'exPrivateNote',
      ),
      const ExploreGroup(GlowDomain.learn, <ExploreEntry>[
        ExploreEntry(
          icon: Icons.auto_stories_outlined,
          titleKey: 'sectionStudy',
          subtitleKey: 'studyProgress',
          route: '/study',
        ),
        ExploreEntry(
          icon: Icons.school_outlined,
          titleKey: 'acTitle',
          subtitleKey: 'acSubtitle',
          route: '/academy',
        ),
        ExploreEntry(
          icon: Icons.translate,
          titleKey: 'sectionLanguage',
          subtitleKey: 'decks',
          route: '/language',
        ),
        ExploreEntry(
          icon: Icons.local_library_outlined,
          titleKey: 'lbTitle',
          subtitleKey: 'lbSubtitle',
          route: '/library',
        ),
      ]),
      const ExploreGroup(GlowDomain.review, <ExploreEntry>[
        ExploreEntry(
          icon: Icons.query_stats,
          titleKey: 'rvTitle',
          subtitleKey: 'rvSubtitle',
          route: '/reviews',
        ),
      ]),
      ExploreGroup(GlowDomain.app, <ExploreEntry>[
        const ExploreEntry(
          icon: Icons.settings_outlined,
          titleKey: 'sectionSettings',
          subtitleKey: 'appearance',
          route: '/settings',
        ),
        if (assistant)
          const ExploreEntry(
            icon: Icons.chat_bubble_outline,
            titleKey: 'asTitle',
            subtitleKey: 'asSubtitle',
            route: '/assistant',
          ),
        const ExploreEntry(
          icon: Icons.lightbulb_outline,
          titleKey: 'sgTitle',
          subtitleKey: 'exSuggestSub',
          route: '/suggest',
        ),
      ]),
    ];

class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final state = AppState.of(context);
    final groups = exploreGroups(assistant: AssistantClient.available);

    return GlowPage(
      title: context.tr(GlowDomain.explore.labelKey),
      padding: EdgeInsets.zero,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              GlowSpace.lg,
              GlowSpace.sm,
              GlowSpace.lg,
              GlowSpace.xl,
            ),
            children: <Widget>[
              _AccountCard(state: state),
              const SizedBox(height: GlowSpace.md),
              const SearchEntryBar(),
              const SizedBox(height: GlowSpace.md),
              Text(
                context.tr('exSub'),
                style: TextStyle(
                  color: c.onSurfaceVariant,
                  fontSize: GlowType.secondary,
                  height: 1.5,
                ),
              ),
              for (final group in groups) ...<Widget>[
                GlowGroupHeader(
                  domain: group.domain,
                  note: group.noteKey == null ? null : context.tr(group.noteKey!),
                ),
                GlowGroupCard(
                  children: <Widget>[
                    for (final e in group.entries)
                      GlowListRow(
                        key: Key('explore-${e.route}'),
                        icon: e.icon,
                        tone: group.domain.tone(c),
                        title: context.tr(e.titleKey),
                        subtitle: e.subtitleKey == null ? null : context.tr(e.subtitleKey!),
                        onTap: () => openRoute(context, e.route),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// بطاقة الحساب أعلى الصفحة. النص أبيض عمدًا: تدرّج البطل داكن في كل اللوحات.
class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final l10n = context.l10n;
    final name = state.user?.displayName?.trim() ?? '';
    return GlowCard(
      gradient: c.heroGradient,
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 24,
            backgroundColor: Colors.white24,
            child: Text(
              name.isNotEmpty ? name.substring(0, 1) : 'G',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ),
          const SizedBox(width: GlowSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  state.user?.displayName ?? l10n.welcome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  state.user?.email ?? '',
                  style: const TextStyle(color: Colors.white70, fontSize: GlowType.caption),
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
    );
  }
}
