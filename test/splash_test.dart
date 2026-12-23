import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/widgets/glow_splash.dart';

void main() {
  testWidgets('splash shows at once, then fades into the app after the minimum time',
      (tester) async {
    final done = Completer<Widget>()..complete(const Text('app-ready'));
    await tester.pumpWidget(GlowBootstrap(init: () => done.future));
    await tester.pump();
    expect(find.byKey(const Key('glow-splash')), findsOneWidget);
    expect(find.text('Glowara'), findsOneWidget);
    expect(find.text('app-ready'), findsNothing);

    // قبل انقضاء الحد الأدنى: ما زالت الشاشة ظاهرة حتى لو اكتملت التهيئة.
    await tester.pump(kSplashMinDuration - const Duration(milliseconds: 100));
    expect(find.text('app-ready'), findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(kSplashFade + const Duration(milliseconds: 50));
    expect(find.text('app-ready'), findsOneWidget);
    expect(find.byKey(const Key('glow-splash')), findsNothing);
  });

  testWidgets('a slow init keeps the splash until it finishes', (tester) async {
    final slow = Completer<Widget>();
    await tester.pumpWidget(GlowBootstrap(init: () => slow.future));
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('glow-splash')), findsOneWidget);

    slow.complete(const Text('late-app'));
    await tester.pump();
    await tester.pump(kSplashFade + const Duration(milliseconds: 50));
    expect(find.text('late-app'), findsOneWidget);
  });

  testWidgets('splash renders in light and dark without errors', (tester) async {
    for (final b in <Brightness>[Brightness.light, Brightness.dark]) {
      tester.platformDispatcher.platformBrightnessTestValue = b;
      await tester.pumpWidget(const Directionality(
        textDirection: TextDirection.ltr,
        child: GlowSplash(),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  });
}
