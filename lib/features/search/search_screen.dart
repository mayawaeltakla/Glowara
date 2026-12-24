/// بحث عام: «إلى أين تريدين الذهاب؟». يبحث في أسماء الأقسام فقط ويفتحها،
/// ولا يقرأ أي بيانات شخصية.
library glowara.feature.search;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/navigation/glow_nav.dart';
import 'package:glowara/core/services/assistant_client.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/theme/glow_domains.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:glowara/features/explore/explore_screen.dart';

/// نتيجة بحث: قسم واحد قابل للفتح.
class SearchTarget {
  const SearchTarget({
    required this.icon,
    required this.titleKey,
    required this.route,
    required this.domain,
    this.subtitleKey,
  });

  final IconData icon;
  final String titleKey;
  final String? subtitleKey;
  final String route;
  final GlowDomain domain;
}

/// كل الوجهات القابلة للبحث: التبويبات المباشرة + كل ما في «استكشاف».
List<SearchTarget> searchTargets({required bool assistant}) => <SearchTarget>[
      const SearchTarget(
        icon: Icons.mosque_outlined,
        titleKey: 'worship',
        route: '/worship',
        domain: GlowDomain.worship,
      ),
      const SearchTarget(
        icon: Icons.task_alt,
        titleKey: 'tasks',
        route: '/tasks',
        domain: GlowDomain.plan,
      ),
      for (final e in kReviewEntries)
        SearchTarget(
          icon: e.icon,
          titleKey: e.titleKey,
          subtitleKey: e.subtitleKey,
          route: e.route,
          domain: GlowDomain.review,
        ),
      for (final g in exploreGroups(assistant: assistant))
        for (final e in g.entries)
          SearchTarget(
            icon: e.icon,
            titleKey: e.titleKey,
            subtitleKey: e.subtitleKey,
            route: e.route,
            domain: g.domain,
          ),
    ];

/// توحيد النص للمطابقة: أحرف صغيرة، بلا تشكيل، وألف/ياء/تاء مربوطة موحّدة.
String normalizeSearch(String s) {
  var t = s.toLowerCase().trim();
  t = t.replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '');
  t = t
      .replaceAll(RegExp('[\u0622\u0623\u0625]'), '\u0627')
      .replaceAll('\u0649', '\u064A')
      .replaceAll('\u0629', '\u0647');
  return t;
}

/// يرشّح [targets] بحسب [query] على العنوان والوصف واسم المجال.
List<SearchTarget> filterTargets(
  List<SearchTarget> targets,
  String query,
  String Function(String key) tr,
) {
  final q = normalizeSearch(query);
  if (q.isEmpty) return targets;
  final words = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  bool matches(SearchTarget t) {
    final hay = normalizeSearch(<String>[
      tr(t.titleKey),
      if (t.subtitleKey != null) tr(t.subtitleKey!),
      tr(t.domain.labelKey),
    ].join(' '));
    return words.every(hay.contains);
  }

  return targets.where(matches).toList();
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final all = searchTargets(assistant: AssistantClient.available);
    final shown = filterTargets(all, _controller.text, context.tr);
    return GlowPage(
      title: context.tr('srTitle'),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: <Widget>[
              TextField(
                key: const Key('search-field'),
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: context.tr('srHint'),
                ),
              ),
              const SizedBox(height: GlowSpace.md),
              Expanded(
                child: shown.isEmpty
                    ? Center(
                        child: Text(
                          context.tr('srNone'),
                          key: const Key('search-none'),
                          style: TextStyle(color: c.onSurfaceVariant),
                        ),
                      )
                    : ListView(
                        children: <Widget>[
                          GlowGroupCard(
                            children: <Widget>[
                              for (final t in shown)
                                GlowListRow(
                                  key: Key('search-${t.route}'),
                                  icon: t.icon,
                                  tone: t.domain.tone(c),
                                  title: context.tr(t.titleKey),
                                  subtitle: context.tr(t.domain.labelKey),
                                  onTap: () => openRoute(context, t.route),
                                ),
                            ],
                          ),
                          const SizedBox(height: GlowSpace.xl),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط بحث يظهر في الرئيسية و«استكشاف» ويفتح صفحة البحث.
class SearchEntryBar extends StatelessWidget {
  const SearchEntryBar({super.key, this.onOpen});

  /// بديل لفتح البحث (القائمة المنسدلة تغلق نفسها أولًا).
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return Semantics(
      button: true,
      label: context.tr('srHint'),
      excludeSemantics: true,
      child: InkWell(
        key: const Key('search-entry'),
        borderRadius: BorderRadius.circular(GlowRadius.pill),
        onTap: onOpen ?? () => openRoute(context, '/search'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: GlowSpace.lg),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(GlowRadius.pill),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.search, color: c.onSurfaceVariant, size: 20),
              const SizedBox(width: GlowSpace.md),
              Expanded(
                child: Text(
                  context.tr('srHint'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontSize: GlowType.secondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
