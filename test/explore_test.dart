import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/navigation/glow_nav.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/theme/glow_domains.dart';
import 'package:glowara/features/explore/explore_screen.dart';

/// المسارات التي كانت في شاشة «المزيد» القديمة (ما عدا المساعد المشروط).
const _legacyMoreRoutes = <String>[
  '/calendar', '/weekly-reset', '/dashboard', '/moment', '/insights', '/corner',
  '/cycle', '/year-review', '/ramadan', '/programs', '/hard-day', '/challenges',
  '/recipes', '/vision', '/appointments', '/suggest', '/dreams', '/library',
  '/routines', '/nutrition', '/academy', '/milestones', '/study', '/care',
  '/health', '/journal', '/language', '/progress', '/habits', '/settings',
];

void main() {
  final groups = exploreGroups(assistant: false);
  final entries = <ExploreEntry>[for (final g in groups) ...g.entries, ...kReviewEntries];

  test('every feature that was in "More" is still reachable, exactly once', () {
    final routes = entries.map((e) => e.route).toList();
    for (final r in _legacyMoreRoutes) {
      expect(routes.where((x) => x == r).length, 1, reason: r);
    }
    expect(routes.toSet().length, routes.length, reason: 'no duplicate rows');
    expect(routes, contains('/quran'));
  });

  test('the six review screens sit behind one "My reviews" entry', () {
    final review = groups.firstWhere((g) => g.domain == GlowDomain.review);
    expect(review.entries.map((e) => e.route), <String>['/reviews']);
    expect(
      kReviewEntries.map((e) => e.route).toSet(),
      <String>{'/progress', '/dashboard', '/insights', '/milestones', '/weekly-reset', '/year-review'},
    );
  });

  test('assistant row appears only when the assistant is available', () {
    final without = exploreGroups(assistant: false).expand((g) => g.entries);
    final withIt = exploreGroups(assistant: true).expand((g) => g.entries);
    expect(without.any((e) => e.route == '/assistant'), isFalse);
    expect(withIt.any((e) => e.route == '/assistant'), isTrue);
  });

  test('groups are the planned domains and no group is crowded', () {
    expect(
      groups.map((g) => g.domain).toList(),
      <GlowDomain>[
        GlowDomain.worship,
        GlowDomain.plan,
        GlowDomain.care,
        GlowDomain.private,
        GlowDomain.learn,
        GlowDomain.review,
        GlowDomain.app,
      ],
    );
    for (final g in groups) {
      expect(g.entries.length, inInclusiveRange(1, 8), reason: g.domain.name);
    }
  });

  test('each feature has its own icon (no duplicates)', () {
    final icons = entries.map((e) => e.icon.codePoint).toList();
    expect(icons.toSet().length, icons.length);
  });

  test('every title and subtitle key exists in Arabic and English', () async {
    for (final lang in <String>['ar', 'en']) {
      final l = await const AppLocalizationsDelegate().load(Locale(lang));
      final keys = <String>[
        for (final e in entries) ...<String>[e.titleKey, if (e.subtitleKey != null) e.subtitleKey!],
        for (final d in GlowDomain.values) d.labelKey,
        'exSub',
        'exPrivateNote',
      ];
      for (final k in keys) {
        expect(l[k], isNot(k), reason: '$lang:$k');
        expect(l[k].trim(), isNotEmpty, reason: '$lang:$k');
      }
    }
  });

  test('tab routes are recognised; other routes are not', () {
    for (final p in kTabPaths) {
      expect(isTabRoute(p), isTrue, reason: p);
    }
    expect(isTabRoute('/tasks?day=2026-05-01'), isTrue);
    expect(isTabRoute('/habits'), isFalse);
    expect(isTabRoute('/programs/abc'), isFalse);
    expect(kTabPaths.length, 5);
  });

  test('domain badge colours keep icon contrast >= 3:1 in every palette', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final p in GlowThemes.all) {
      for (final c in <GlowColors>[p.light, p.dark]) {
        for (final d in GlowDomain.values) {
          final badge = glowBadgeColors(c, d.tone(c));
          final bg = Color.alphaBlend(badge.background, c.surface);
          expect(
            contrast(badge.foreground, bg),
            greaterThanOrEqualTo(3.0),
            reason: '${p.id} ${d.name}',
          );
        }
      }
    }
  });
}
