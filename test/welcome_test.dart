import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/features/auth/auth_screens.dart';

Widget _app(String locale) => MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppThemes.material('serene', Brightness.light, locale: locale, webFonts: false),
      home: const WelcomeScreen(),
    );

void main() {
  for (final entry in <String, String>{'ar': 'بلا نقاط ولا مقارنة ولا ضغط.', 'en': 'No points, no comparison, no pressure.'}.entries) {
    testWidgets('welcome shows the three promises in ${entry.key} and settles its animation', (tester) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(entry.key));
      await tester.pump(); // localization delegates load on the first frame
      // Content is in the tree and tappable at once; the animation only fades it in.
      expect(find.byKey(const Key('welcome-wlPromise1')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byKey(const Key('welcome-wlPromise2')), findsOneWidget);
      expect(find.byKey(const Key('welcome-wlPromise3')), findsOneWidget);
      expect(find.text(entry.value), findsOneWidget);
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 1.0);
      expect(tester.takeException(), isNull, reason: 'no overflow at 400px');
    });
  }

  testWidgets('no overflow at 320px with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MediaQuery(data: const MediaQueryData(size: Size(320, 700), textScaler: TextScaler.linear(1.4)), child: _app('ar')));
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.takeException(), isNull);
  });
}
