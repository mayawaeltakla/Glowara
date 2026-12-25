/// «روتيني وعنايتي»: مكان واحد بأقسام لما يخصّ الروتين اليومي.
///
/// ترتيب وعرض فقط: روتيناتي وعاداتي والعناية بالنفس تبقى شاشات منفصلة بمساراتها
/// وبياناتها ومستودعاتها كما هي، ولا تُدمج بيانات ولا مستودعات.
library glowara.feature.care_hub;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/navigation/glow_nav.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/theme/glow_domains.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';

class CareHubScreen extends StatelessWidget {
  const CareHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GlowPage(
      title: context.tr('hubcareTitle'),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: GlowSpace.md),
                child: Text(
                  context.tr('hubcareSubtitle'),
                  style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.secondary, height: 1.5),
                ),
              ),
              const GlowGroupHeader(domain: GlowDomain.plan),
              GlowGroupCard(
                children: <Widget>[
                  GlowListRow(
                    key: const Key('care-hub-routines'),
                    icon: Icons.checklist,
                    tone: GlowDomain.plan.tone(c),
                    title: context.tr('rtTitle'),
                    subtitle: context.tr('rtSubtitle'),
                    onTap: () => openRoute(context, '/routines'),
                  ),
                  GlowListRow(
                    key: const Key('care-hub-habits'),
                    icon: Icons.emoji_objects,
                    tone: GlowDomain.plan.tone(c),
                    title: context.tr('sectionHabits'),
                    subtitle: context.tr('todayHabits'),
                    onTap: () => openRoute(context, '/habits'),
                  ),
                ],
              ),
              const SizedBox(height: GlowSpace.lg),
              const GlowGroupHeader(domain: GlowDomain.care),
              GlowGroupCard(
                children: <Widget>[
                  GlowListRow(
                    key: const Key('care-hub-self'),
                    icon: Icons.spa,
                    tone: GlowDomain.care.tone(c),
                    title: context.tr('sectionCare'),
                    subtitle: context.tr('hubcareSelfSub'),
                    onTap: () => openRoute(context, '/care/self'),
                  ),
                ],
              ),
              const SizedBox(height: GlowSpace.xl),
            ],
          ),
        ),
      ),
    );
  }
}
