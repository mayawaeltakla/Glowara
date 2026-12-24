/// «مراجعاتي»: مدخل واحد مرتّب لشاشات النظر إلى ما مضى.
///
/// ترتيب وعرض فقط: كل شاشة تبقى كما هي بمسارها وبياناتها، ولا تُدمج بيانات.
library glowara.feature.reviews;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/navigation/glow_nav.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/theme/glow_domains.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:glowara/features/explore/explore_screen.dart';

class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GlowPage(
      title: context.tr('rvTitle'),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: GlowSpace.md),
                child: Text(
                  context.tr('rvSubtitle'),
                  style: TextStyle(
                    color: c.onSurfaceVariant,
                    fontSize: GlowType.secondary,
                    height: 1.5,
                  ),
                ),
              ),
              GlowGroupCard(
                children: <Widget>[
                  for (final e in kReviewEntries)
                    GlowListRow(
                      key: Key('review-${e.route}'),
                      icon: e.icon,
                      tone: GlowDomain.review.tone(c),
                      title: context.tr(e.titleKey),
                      subtitle: e.subtitleKey == null ? null : context.tr(e.subtitleKey!),
                      onTap: () => openRoute(context, e.route),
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
