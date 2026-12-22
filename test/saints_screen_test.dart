// The Menologion screen's search, against the real database: typing filters
// the list (Cyrillic included), clearing brings the whole list back.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/screens/saints_screen.dart';
import 'package:orthodox_way/theme.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await t.pump();
  }
}

void main() {
  setUpAll(() async {
    await TestDatabase.open();
  });

  testWidgets('typing a Cyrillic name filters the list', (tester) async {
    await tester.runAsync(() async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: const SaintsScreen(),
      ));
      await _settle(tester);
      // The full list first: an entry that has nothing to do with Basil.
      expect(find.textContaining('Готских'), findsWidgets);

      await tester.enterText(find.byType(TextField), 'василий');
      await _settle(tester);
      expect(find.textContaining('Василий'), findsWidgets);
      expect(find.textContaining('Готских'), findsNothing);

      await tester.tap(find.byIcon(Icons.clear));
      await _settle(tester);
      expect(find.textContaining('Готских'), findsWidgets);
    });
  });
}
