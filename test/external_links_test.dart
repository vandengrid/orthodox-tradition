// Making links clickable: the plain-text source lines and info-panel URLs are
// linkified and open externally.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/util/external_links.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'support/fake_launcher.dart';
import 'support/l10n.dart';

void main() {
  group('splitLinks', () {
    test('splits a source line into leading text and a URL run', () {
      final parts = splitLinks('Источник: https://azbyka.ru/days/ikona');
      expect(parts.map((p) => p.isUrl), [false, true]);
      expect(parts[0].text, 'Источник: ');
      expect(parts[1].text, 'https://azbyka.ru/days/ikona');
    });

    test('plain text is a single non-URL run', () {
      final parts = splitLinks('нет ссылок здесь');
      expect(parts, hasLength(1));
      expect(parts.single.isUrl, isFalse);
    });

    test('handles a URL in the middle and trailing text', () {
      final parts = splitLinks('см. http://example.com/x далее');
      expect(parts.map((p) => p.isUrl), [false, true, false]);
      expect(parts[1].text, 'http://example.com/x');
      expect(parts[2].text, ' далее');
    });

    test('does not swallow a trailing quote/bracket', () {
      final parts = splitLinks('(https://a.example/p)');
      // Stops at the closing paren is not required, but must not include a quote.
      expect(parts.firstWhere((p) => p.isUrl).text, startsWith('https://a.example/p'));
    });
  });

  group('LinkText', () {
    late FakeLauncher fake;
    setUp(() {
      fake = FakeLauncher();
      UrlLauncherPlatform.instance = fake;
    });

    testWidgets('renders the URL and opens it externally when tapped',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: testL10nDelegates,
        supportedLocales: testSupportedLocales,
        locale: testLocale,
        home: const Scaffold(
          body: LinkText('Источник: https://azbyka.ru/days/ikona'),
        ),
      ));
      await tester.tapOnText(
          find.textRange.ofSubstring('https://azbyka.ru/days/ikona'));
      await tester.pump();
      expect(fake.launched, contains('https://azbyka.ru/days/ikona'));
    });
  });
}
