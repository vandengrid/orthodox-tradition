// Dialogs keep a readable width on a wide desktop or browser window.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/screens/detail_screen.dart';
import 'package:orthodox_way/theme.dart';

import 'support/l10n.dart';

void main() {
  testWidgets('the AI-translation notice is no wider than a dialog should be',
      (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.dark),
      localizationsDelegates: testL10nDelegates,
      supportedLocales: testSupportedLocales,
      locale: testLocale,
      home: const Scaffold(
        body: Center(child: AiTranslationBadge(lang: 'en')),
      ),
    ));
    await tester.tap(find.byType(AiTranslationBadge));
    await tester.pumpAndSettle();
    // The visible card: the dialog's own Material, not the full-screen route.
    final dialog = tester.getSize(find
        .descendant(of: find.byType(AlertDialog), matching: find.byType(Material))
        .first);
    expect(dialog.width, lessThanOrEqualTo(kDialogMaxWidth));
    // Still a real dialog, not squeezed to the minimum.
    expect(dialog.width, greaterThan(280));
  });
}
