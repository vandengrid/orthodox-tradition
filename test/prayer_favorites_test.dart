// Bookmarking prayers: a per-row toggle, an app-bar button that opens the
// favorites list, and the favorites screen itself — end to end over the real DB.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/screens/prayers_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/theme_controller.dart';
import 'package:orthodox_way/user_data_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';
import 'support/test_database.dart';

void main() {
  setUpAll(() async => TestDatabase.open());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await tester.pump();
    }
  }

  testWidgets('bookmarking a prayer adds it to the favorites list',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    ThemeController.instance.resetForTest();
    SettingsController.instance.resetForTest();
    UserDataController.instance.resetForTest();
    tester.view.physicalSize = const Size(500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final data = UserDataController.instance;

    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: const PrayersScreen(),
      ));
      await settle(tester);
      // Expand the first section to reveal its prayers.
      await tester.tap(find.byType(ExpansionTile).first);
      await settle(tester);
    });

    expect(data.prayerFavorites, isEmpty);
    // Bookmark the first prayer via its trailing toggle.
    final toggle = tester.widget<IconButton>(find
        .ancestor(
            of: find.byIcon(Icons.bookmark_border),
            matching: find.byType(IconButton))
        .first);
    toggle.onPressed!();
    await tester.pump();
    expect(data.prayerFavorites, hasLength(1));

    // Open the favorites list from the app bar and see the bookmarked prayer.
    await tester.runAsync(() async {
      final open = tester.widget<IconButton>(find
          .ancestor(
              of: find.byIcon(Icons.bookmarks_outlined),
              matching: find.byType(IconButton))
          .first);
      open.onPressed!();
      await settle(tester);
    });

    expect(find.byType(PrayerFavoritesScreen), findsOneWidget);
    expect(find.text(data.prayerFavorites.first.name), findsWidgets);

    // Removing it from the list empties the favorites.
    final remove = tester.widget<IconButton>(find
        .ancestor(
            of: find.byIcon(Icons.bookmark),
            matching: find.byType(IconButton))
        .first);
    remove.onPressed!();
    await tester.pump();
    expect(data.prayerFavorites, isEmpty);
  });
}
