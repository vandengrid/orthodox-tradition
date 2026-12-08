// «О программе» — the one page that makes claims about the app itself, so the
// claims are pinned here: that it names every menu entry, that it says the app
// works offline, that its outbound link cannot dead-end, that the version is
// the real one, and that the licenses page is reachable and complete.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/main.dart' show registerBundledLicenses;
import 'package:orthodox_way/screens/about_screen.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/util/app_version.dart';

import 'support/l10n.dart';

const _upstreamUrl = 'https://github.com/AlexandrKozlovskiy/OrthodoxCalendar';
const _storesUrl = 'https://vandengrid.com/portfolio/tradition';

/// Phone *width*, so the layout is the narrow one, with a viewport tall enough
/// to build the whole page.
///
/// The height matters: the body is a lazy [ListView], and at a real 892px only
/// the first five rows get laid out — `find` then reports the rest as absent,
/// which is the same trap that once made a crescent-icon guard vacuous. Width is
/// what the layout depends on, and 412 is what caught the badge overflowing.
const Size _tallPhone = Size(412, 2400);

Future<void> _pump(WidgetTester tester,
    {Size size = _tallPhone, String? version}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    localizationsDelegates: testL10nDelegates,
    supportedLocales: testSupportedLocales,
    locale: testLocale,
    home: AboutScreen(version: version),
  ));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(AppVersion.debugReset);

  testWidgets('shows the version it is given, not a hardcoded one',
      (tester) async {
    await _pump(tester, version: '9.8.7');
    expect(find.text('Версия'), findsOneWidget);
    expect(find.text('9.8.7'), findsOneWidget);
    expect(find.text('1.0.0'), findsNothing);
  });

  testWidgets('falls back to the version read at bootstrap', (tester) async {
    await AppVersion.load(source: () async => '2.3.4');
    await _pump(tester);
    expect(find.text('2.3.4'), findsOneWidget);
  });

  testWidgets('leaves the version out when the platform cannot report it',
      (tester) async {
    await AppVersion.load(source: () async => throw MissingPluginException());
    expect(AppVersion.current, isNull);
    await _pump(tester);
    expect(find.text('Версия'), findsNothing);
  });

  testWidgets('the Лицензии entry opens the licenses page', (tester) async {
    await _pump(tester, version: '9.8.7');
    expect(find.text(kAppLegalese), findsOneWidget);
    await tester.tap(find.text('Лицензии'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    final page = tester.widget<LicensePage>(find.byType(LicensePage));
    expect(page.applicationName, 'Orthodox Tradition');
    expect(page.applicationVersion, '9.8.7');
    expect(page.applicationLegalese, '© 2026 Vandengrid LLC');
  });

  test('registers the font, upstream Apache and third-party licences',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    registerBundledLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    String textOf(String package) => entries
        .firstWhere((e) => e.packages.contains(package))
        .paragraphs
        .map((p) => p.text)
        .join('\n');

    expect(textOf('Ponomar Unicode'), contains('SIL OPEN FONT LICENSE'));
    final upstream = textOf('Православный календарь (Orthodox Calendar)');
    expect(upstream, contains(_upstreamUrl));
    expect(upstream, contains('Vandengrid LLC'));
    // The full licence text, as Apache-2.0 §4(a) asks — not just a URL.
    expect(upstream, contains('Version 2.0, January 2004'));
    expect(upstream, contains('END OF TERMS AND CONDITIONS'));
    final thirdParty = textOf('THIRD-PARTY-LICENSES');
    expect(thirdParty, contains('Modifications by Vandengrid LLC'));
    expect(thirdParty, contains('LICENSES/Apache-2.0.txt'));
  });

  testWidgets('says the app works offline', (tester) async {
    await _pump(tester);
    expect(find.textContaining('офлайн'), findsWidgets);
    // The badge glyph, not just the words: a crossed-out cloud is what carries
    // the claim at a glance.
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
  });

  testWidgets('lists every entry of the navigation drawer', (tester) async {
    await _pump(tester);
    // Kept in step with AppDrawer by hand. If an entry is added to the menu and
    // not here, this list is what makes the omission visible.
    const entries = [
      'Календарь',
      'Молитвослов',
      'Библия',
      'Месяцеслов',
      'Праздники',
      'Дни поминовения',
      'Посты',
      'Справочник',
    ];
    for (final entry in entries) {
      expect(find.textContaining(entry), findsWidgets, reason: entry);
    }
  });

  testWidgets('credits the original app and shows its source URL',
      (tester) async {
    await _pump(tester);
    expect(find.textContaining('Котюк'), findsOneWidget);
    expect(find.text(_upstreamUrl), findsOneWidget);
  });

  testWidgets('links to the app on other devices, above the source link',
      (tester) async {
    await _pump(tester);
    expect(find.textContaining('на других устройствах'), findsOneWidget);
    final stores = find.textContaining(_storesUrl);
    expect(stores, findsOneWidget);
    // Above the original app's source link, as asked.
    expect(tester.getTopLeft(stores).dy,
        lessThan(tester.getTopLeft(find.text(_upstreamUrl)).dy));
  });

  testWidgets('the page fits a phone width without overflowing',
      (tester) async {
    // An overflow is reported to FlutterError, which testWidgets turns into a
    // failure — so reaching the end of this test is the assertion. It caught the
    // badge running 33px past the edge of its row.
    await _pump(tester, size: const Size(412, 892));
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text(_upstreamUrl), findsOneWidget);
  });

  testWidgets('copies the URL when no browser can open it', (tester) async {
    // Modelling a device with nothing registered for https: the platform side
    // answers the launch with `false`. Without the fallback the tap would do
    // nothing at all and the link would be a dead end.
    String? copied;
    void mock(MethodChannel channel, Future<Object?> Function(MethodCall) h) {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, h);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null));
    }

    mock(const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async => false);
    mock(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });

    await _pump(tester);
    await tester.tap(find.text(_upstreamUrl));
    await tester.pumpAndSettle();

    expect(copied, _upstreamUrl);
    expect(find.textContaining('скопирована'), findsOneWidget);
  });
}
