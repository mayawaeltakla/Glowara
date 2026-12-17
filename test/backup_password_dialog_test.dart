import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/backup_password_dialog.dart';

String? _result;
bool _done = false;

Future<void> _open(WidgetTester tester, {required bool create}) async {
  _result = null;
  _done = false;
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[AppLocalizationsDelegate(), GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: AppThemes.material('serene', Brightness.light, locale: 'ar', webFonts: false),
    home: Builder(builder: (context) => Scaffold(body: TextButton(key: const Key('open'), onPressed: () async { _result = await showDialog<String>(context: context, builder: (_) => BackupPasswordDialog(create: create)); _done = true; }, child: const Text('x')))),
  ));
  await tester.pump();
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('create: warns, refuses short and mismatched, returns password', (tester) async {
    await _open(tester, create: true);
    expect(find.byKey(const Key('bc-warning')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('bc-password')), 'short');
    await tester.enterText(find.byKey(const Key('bc-confirm')), 'short');
    await tester.tap(find.byKey(const Key('bc-ok')));
    await tester.pump();
    expect(find.text('كلمة السر قصيرة. استعملي 8 أحرف على الأقل.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('bc-password')), 'long enough pass');
    await tester.enterText(find.byKey(const Key('bc-confirm')), 'different pass 99');
    await tester.tap(find.byKey(const Key('bc-ok')));
    await tester.pump();
    expect(find.text('كلمتا السر غير متطابقتين.'), findsOneWidget);
    expect(_done, false);
    await tester.enterText(find.byKey(const Key('bc-confirm')), 'long enough pass');
    await tester.tap(find.byKey(const Key('bc-ok')));
    await tester.pumpAndSettle();
    expect(_result, 'long enough pass');
  });

  testWidgets('enter: no warning, no confirm field, cancel returns null', (tester) async {
    await _open(tester, create: false);
    expect(find.byKey(const Key('bc-warning')), findsNothing);
    expect(find.byKey(const Key('bc-confirm')), findsNothing);
    await tester.tap(find.byKey(const Key('bc-cancel')));
    await tester.pumpAndSettle();
    expect(_done, true);
    expect(_result, isNull);
  });
}
