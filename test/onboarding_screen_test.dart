import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/screens/onboarding_screen.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/l10n.dart';

/// Pumps the chooser content on its own, for the selection-behaviour tests.
Future<void> _pumpView(WidgetTester tester, {VoidCallback? onDone}) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: Scaffold(
      body: SingleChildScrollView(
        child: OnboardingView(onDone: onDone ?? () {}),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Pumps a bare host and opens the real modal over it.
Future<BuildContext> _openDialog(WidgetTester tester) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: const Scaffold(body: SizedBox.expand()),
  ));
  final context = tester.element(find.byType(Scaffold));
  // Not awaited: the future completes only when the modal is dismissed.
  showOnboardingDialog(context);
  await tester.pumpAndSettle();
  return context;
}

void main() {
  setUp(() {
    SettingsController.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('the view shows the welcome, all three groups and the button',
      (tester) async {
    await _pumpView(tester);
    expect(find.text('Православная Традиция'), findsOneWidget);
    expect(find.textContaining('Выберите языки'), findsOneWidget);
    expect(find.text('ЯЗЫК ИНТЕРФЕЙСА'), findsOneWidget);
    expect(find.text('ЯЗЫК МОЛИТВ'), findsOneWidget);
    expect(find.text('ЯЗЫК БИБЛИИ'), findsOneWidget);
    expect(find.text('Системный'), findsOneWidget);
    expect(find.text('RU - Гражданский'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Начать'), findsOneWidget);
  });

  testWidgets('no label runs under its check, even with a large system font',
      (tester) async {
    // A phone at a large font size drew the longest Bible label under the
    // selected chip's check (the width was measured at the base size).
    tester.view.physicalSize = const Size(1080, 2316);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final s = SettingsController.instance;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.dark),
      localizationsDelegates: testL10nDelegates,
      supportedLocales: testSupportedLocales,
      locale: const Locale('en'),
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
        child: Scaffold(
          body: SingleChildScrollView(child: OnboardingView(onDone: () {})),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await s.setBibleTranslation('brenton_kjv');
    await s.setPrayersLanguage('jv');
    await tester.pumpAndSettle();
    final checks = find.byIcon(Icons.check_rounded);
    expect(checks, findsWidgets);
    for (final check in checks.evaluate()) {
      final checkBox = tester.getRect(find.byWidget(check.widget));
      // the label in the same chip: the Text that shares the check's Stack
      final stack = find.ancestor(of: find.byWidget(check.widget), matching: find.byType(Stack)).first;
      final label = find.descendant(of: stack, matching: find.byType(Text)).first;
      final labelBox = tester.getRect(label);
      expect(labelBox.left, greaterThanOrEqualTo(checkBox.right),
          reason: '${(tester.widget<Text>(label)).data} overlaps its check');
    }
  });

  testWidgets('picking the English interface preselects Jordanville prayers + Brenton/KJV',
      (tester) async {
    await _pumpView(tester);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    final s = SettingsController.instance;
    expect(s.interfaceLanguage, 'en');
    expect(s.prayersLanguage, 'jv');
    expect(s.bibleTranslation, 'brenton_kjv');
    expect(find.text('EN - Brenton Septuagint / KJV'), findsWidgets);
  });

  testWidgets('each axis stays independently adjustable', (tester) async {
    await _pumpView(tester);
    await tester.tap(find.text('RU - Церковно-славянский'));
    await tester.pumpAndSettle();

    final s = SettingsController.instance;
    expect(s.prayersLanguage, 'cs');
    expect(s.interfaceLanguage, 'system');
    expect(s.bibleTranslation, 'synodal');
  });

  testWidgets('the affirmative button calls onDone', (tester) async {
    var done = 0;
    await _pumpView(tester, onDone: () => done++);
    await tester.tap(find.widgetWithText(FilledButton, 'Начать'));
    await tester.pump();
    expect(done, 1);
  });

  testWidgets('the modal marks onboarding complete the moment it is shown',
      (tester) async {
    expect(SettingsController.instance.needsOnboarding, isTrue);
    await _openDialog(tester);

    // Visible over the host…
    expect(find.text('Системный'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Начать'), findsOneWidget);
    // …and already recorded, so a restart before dismissal would not re-show it.
    expect(SettingsController.instance.needsOnboarding, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(SettingsController.onboardingKey), isTrue);
  });

  testWidgets('the close button dismisses the modal', (tester) async {
    await _openDialog(tester);
    expect(find.widgetWithText(FilledButton, 'Начать'), findsOneWidget);

    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Начать'), findsNothing);
  });

  testWidgets('the affirmative button dismisses the modal', (tester) async {
    await _openDialog(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Начать'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Начать'), findsNothing);
  });
}
