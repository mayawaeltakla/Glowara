import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/features/explore/explore_screen.dart';
import 'package:glowara/features/reviews/reviews_screen.dart';
import 'package:glowara/features/search/search_screen.dart';

void main() {
  for (final palette in GlowThemes.ids()) {
    for (final lang in <String>['ar', 'en']) {
      testWidgets('reviews page lists all six screens: $palette $lang', (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(lang),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppThemes.material(palette, Brightness.dark, locale: lang, webFonts: false),
            builder: (context, child) => Directionality(
              textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
            home: const ReviewsScreen(),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        for (final e in kReviewEntries) {
          expect(find.byKey(Key('review-${e.route}'), skipOffstage: false), findsOneWidget, reason: e.route);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  test('each review screen can still be found through search', () {
    final routes = searchTargets(assistant: false).map((t) => t.route).toSet();
    for (final e in kReviewEntries) {
      expect(routes, contains(e.route));
    }
    expect(routes, contains('/reviews'));
  });
}
