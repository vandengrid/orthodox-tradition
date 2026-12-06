import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/l10n/app_localizations.dart';
import 'package:orthodox_way/l10n/labels.dart';
import 'package:orthodox_way/screens/settings_screen.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/theme_controller.dart';
import 'package:orthodox_way/widgets/app_drawer.dart';
import 'package:orthodox_way/widgets/orthodox_cross.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';

/// Every crescent-moon glyph in the Material icon set.
///
/// The app deliberately replaced a crescent (`Icons.brightness_3`) with an
/// Orthodox cross, because a crescent is an Islamic symbol and wrong for this
/// app. The day/night switch then reintroduced one via `Icons.dark_mode` — same
/// glyph, eleven rows below the cross. This list exists so that cannot recur.
const crescents = <IconData>[
  Icons.dark_mode,
  Icons.dark_mode_outlined,
  Icons.brightness_2,
  Icons.brightness_3,
  Icons.nights_stay,
  Icons.bedtime,
  Icons.mode_night,
  Icons.nightlight,
  Icons.nightlight_round,
];

Future<void> _pumpDrawer(WidgetTester tester, Brightness brightness) async {
  // Tall enough for the whole menu. At the default 600px the drawer's ListView
  // never builds the "ДРУГИЕ ОПЦИИ" section, so a guard on those icons would
  // pass while inspecting nothing.
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final key = GlobalKey<ScaffoldState>();
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode:
        brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: Scaffold(
      key: key,
      appBar: AppBar(title: const Text('Календарь')),
      drawer: AppDrawer(onCalendar: () {}),
      body: const SizedBox(),
    ),
  ));
  key.currentState!.openDrawer();
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ThemeController.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  for (final brightness in Brightness.values) {
    testWidgets('no icon in the drawer is a crescent (${brightness.name})',
        (tester) async {
      await _pumpDrawer(tester, brightness);

      final icons = tester
          .widgetList<Icon>(find.byType(Icon))
          .map((i) => i.icon)
          .toList();

      // Prove the whole menu was actually built before asserting on it — an
      // unscrolled drawer silently omits the entries below the fold, and the
      // day/night switch is the last one.
      expect(find.text('Режим День/Ночь'), findsOneWidget);
      expect(find.text('О программе'), findsOneWidget);
      // One fewer than the entry count: Дни поминовения uses the drawn Orthodox
      // cross rather than a font icon, so it is not an Icon.
      expect(icons.length, greaterThanOrEqualTo(9),
          reason: 'expected every menu entry to be laid out');

      for (final crescent in crescents) {
        expect(icons, isNot(contains(crescent)),
            reason: '$crescent is a crescent moon; use a non-crescent glyph');
      }
    });
  }

  testWidgets('the header shows the Orthodox cross', (tester) async {
    await _pumpDrawer(tester, Brightness.light);
    // Scoped to the header: the cross also appears as the Дни поминовения
    // glyph, so an unscoped findsOneWidget would now be wrong for the right
    // reason.
    expect(
        find.descendant(
            of: find.byType(DrawerHeader),
            matching: find.byType(OrthodoxCross)),
        findsOneWidget);
  });

  testWidgets('Дни поминовения is marked with the Orthodox cross',
      (tester) async {
    await _pumpDrawer(tester, Brightness.light);
    expect(
        find.descendant(
            of: find.ancestor(
                of: find.text('Дни поминовения'),
                matching: find.byType(ListTile)),
            matching: find.byType(OrthodoxCross)),
        findsOneWidget);
  });

  testWidgets('Праздники and Посты use quiet, non-secular glyphs',
      (tester) async {
    await _pumpDrawer(tester, Brightness.light);
    final icons = tester
        .widgetList<Icon>(find.byType(Icon))
        .map((i) => i.icon)
        .toList();
    // The originals were a party popper and a crossed-out fork; neither the
    // filled nor the outlined food glyph should come back, because both frame
    // fasting as a diet.
    expect(icons, isNot(contains(Icons.celebration)));
    expect(icons, isNot(contains(Icons.no_food)));
    expect(icons, isNot(contains(Icons.no_meals)));
    expect(icons, isNot(contains(Icons.no_meals_outlined)));
    expect(icons, contains(Icons.church_outlined));
    expect(icons, contains(Icons.hourglass_empty));
  });

  testWidgets('Изречения старцев is no longer a menu entry', (tester) async {
    await _pumpDrawer(tester, Brightness.light);
    // The day view carries a saying and links to the full collection.
    expect(find.text('Изречения старцев'), findsNothing);
  });

  testWidgets('the cross is excluded from the semantics tree when decorative',
      (tester) async {
    await _pumpDrawer(tester, Brightness.light);
    // Scoped to the cross. An unscoped `findsWidgets` passes on the barrier that
    // DrawerController renders for itself, so it held even with the cross's own
    // ExcludeSemantics removed.
    // findsWidgets, not findsOneWidget: there are two crosses in the drawer now
    // (the header and Дни поминовения) and both must be excluded.
    final crosses = find.byType(OrthodoxCross);
    expect(crosses, findsNWidgets(2));
    expect(
        find.descendant(of: crosses, matching: find.byType(ExcludeSemantics)),
        findsNWidgets(2));
  });

  testWidgets('Настройки sits after the day/night entry with a gear icon',
      (tester) async {
    await _pumpDrawer(tester, Brightness.light);

    expect(find.text('Настройки'), findsOneWidget);
    final icons = tester
        .widgetList<Icon>(find.byType(Icon))
        .map((i) => i.icon)
        .toList();
    expect(icons, contains(Icons.settings));

    // Order: Режим День/Ночь → Настройки → О программе.
    final mode = tester.getTopLeft(find.text('Режим День/Ночь')).dy;
    final settings = tester.getTopLeft(find.text('Настройки')).dy;
    final about = tester.getTopLeft(find.text('О программе')).dy;
    expect(mode, lessThan(settings));
    expect(settings, lessThan(about));
  });

  testWidgets('tapping Настройки opens the settings screen', (tester) async {
    await _pumpDrawer(tester, Brightness.light);
    await tester.tap(find.text('Настройки'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('the day/night entry flips the theme and stays open',
      (tester) async {
    // Same source as production: the drawer renders themeModeLabel(l10n, mode),
    // so the subtitle assertions resolve through the same catalogue rather than a
    // hand-copied Russian literal.
    final l10n = await AppLocalizations.delegate.load(testLocale);
    await _pumpDrawer(tester, Brightness.light);

    expect(find.text('Режим День/Ночь'), findsOneWidget);
    expect(find.text(themeModeLabel(l10n, ThemeMode.system)), findsOneWidget);

    await tester.tap(find.text('Режим День/Ночь'));
    await tester.pumpAndSettle();

    // Tapped from the day theme, so it must select night.
    expect(ThemeController.instance.mode, ThemeMode.dark);
    // The drawer deliberately stays open so the change is visible immediately.
    expect(find.text('Режим День/Ночь'), findsOneWidget);
    expect(find.text(themeModeLabel(l10n, ThemeMode.dark)), findsOneWidget);
  });
}
