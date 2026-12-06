// The month view is responsive: a seven-column grid on a wide window, a stacked
// agenda list on a narrow (phone) one. Both render real per-day commemorations,
// the fast, great feasts and Sundays.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/screens/home_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

void main() {
  setUpAll(() async {
    await TestDatabase.open();
    SharedPreferences.setMockInitialValues({});
    ThemeController.instance.resetForTest();
    SettingsController.instance.resetForTest();
  });

  Future<void> pumpMonth(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: const Locale('en'),
        home: const HomeScreen(),
      ));
      Future<void> settle() async {
        for (var i = 0; i < 25; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 40));
          await tester.pump();
        }
      }

      await settle();
      await tester.tap(find.byIcon(Icons.calendar_view_month));
      await settle();
    });
  }

  testWidgets('wide window renders the seven-column grid', (tester) async {
    await pumpMonth(tester, const Size(1400, 900));
    // The month view rendered (legend present).
    expect(find.text('Great feast'), findsOneWidget);
    // The grid has a weekday header row.
    expect(find.text('Mon'), findsWidgets);
    // The grid writes the old-style date as a bare number, never the agenda's
    // "O.S." form.
    expect(find.textContaining('O.S.'), findsNothing);
  });

  testWidgets('narrow window renders the agenda list', (tester) async {
    await pumpMonth(tester, const Size(400, 900));
    expect(find.text('Great feast'), findsOneWidget);
    // The agenda labels each day's old-style date with "O.S." (English).
    expect(find.textContaining('O.S.'), findsWidgets);
  });
}
