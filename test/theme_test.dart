import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/widgets/app_bar_tabs.dart';

/// Relative luminance per WCAG 2.1.
double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) +
      0.7152 * channel(c.g) +
      0.0722 * channel(c.b);
}

/// Contrast ratio between two opaque colours, per WCAG 2.1.
double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

bool _isGrey(Color c) {
  final r = (c.r * 255).round();
  final g = (c.g * 255).round();
  final b = (c.b * 255).round();
  return r == g && g == b;
}

/// Renders [body] under [brightness] and hands it a [BuildContext].
Future<T> _underTheme<T>(
  WidgetTester tester,
  Brightness brightness,
  T Function(BuildContext context) body,
) async {
  late T result;
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(brightness),
    home: Builder(builder: (context) {
      result = body(context);
      return const SizedBox();
    }),
  ));
  return result;
}

void main() {
  for (final brightness in Brightness.values) {
    group('buildTheme(${brightness.name})', () {
      final theme = buildTheme(brightness);
      final scheme = theme.colorScheme;

      test('reports the brightness it was asked for', () {
        expect(theme.brightness, brightness);
        expect(scheme.brightness, brightness);
      });

      test('every chrome colour is a neutral grey', () {
        // Enumerated explicitly, with the exemptions named, so a chromatic value
        // cannot hide in a role this list forgot to mention.
        const exempt = {
          'error': 'error states stay red — legibility beats monochrome',
          'onError': 'paired with error',
          'kLiturgicalRed': 'the one intentional chromatic value: it marks '
              'red-letter days, where the colour carries meaning',
          'kLiturgicalRedDark': 'night-theme variant of the same accent',
        };
        final roles = <String, Color>{
          'primary': scheme.primary,
          'onPrimary': scheme.onPrimary,
          'primaryContainer': scheme.primaryContainer,
          'onPrimaryContainer': scheme.onPrimaryContainer,
          'secondary': scheme.secondary,
          'onSecondary': scheme.onSecondary,
          'secondaryContainer': scheme.secondaryContainer,
          'onSecondaryContainer': scheme.onSecondaryContainer,
          'surface': scheme.surface,
          'onSurface': scheme.onSurface,
          'surfaceContainerLowest': scheme.surfaceContainerLowest,
          'surfaceContainerLow': scheme.surfaceContainerLow,
          'surfaceContainer': scheme.surfaceContainer,
          'surfaceContainerHigh': scheme.surfaceContainerHigh,
          'surfaceContainerHighest': scheme.surfaceContainerHighest,
          'onSurfaceVariant': scheme.onSurfaceVariant,
          'outline': scheme.outline,
          'outlineVariant': scheme.outlineVariant,
          'inverseSurface': scheme.inverseSurface,
          'onInverseSurface': scheme.onInverseSurface,
          'error': scheme.error,
          'onError': scheme.onError,
          'appBarBackground': appBarBackground(brightness),
          'appBarForeground': kAppBarForeground,
          // Listed so they are exempted *by name* below rather than by being
          // left out of the map — an omitted role is an invisible exemption.
          'kLiturgicalRed': kLiturgicalRed,
          'kLiturgicalRedDark': kLiturgicalRedDark,
        };
        roles.forEach((name, color) {
          if (exempt.containsKey(name)) return;
          expect(_isGrey(color), isTrue,
              reason: '$name is $color, which is not a neutral grey');
        });
      });

      test('body text is readable on the surface', () {
        expect(contrastRatio(scheme.onSurface, scheme.surface),
            greaterThanOrEqualTo(4.5));
      });

      test('app bar title and icons are readable on the app bar', () {
        final bar = appBarBackground(brightness);
        expect(theme.appBarTheme.backgroundColor, bar);
        expect(theme.appBarTheme.foregroundColor, kAppBarForeground);
        expect(contrastRatio(kAppBarForeground, bar),
            greaterThanOrEqualTo(4.5));
      });

      test('list tile title states its colour instead of inheriting', () {
        final style = theme.listTileTheme.titleTextStyle;
        expect(style?.color, scheme.onSurface);
        // A theme-level style replaces the default rather than merging, so a
        // hand-built TextStyle here would silently drop the font family.
        expect(style?.fontFamily, isNotNull,
            reason: 'must be derived from textTheme, not written from scratch');
      });

      test('body text colour comes from this scheme, not a default one', () {
        expect(theme.textTheme.bodyLarge?.color, scheme.onSurface);
        expect(theme.textTheme.bodyMedium?.color, scheme.onSurface);
      });

      test('no global tabBarTheme overrides the surface-correct defaults', () {
        // A global override would silently paint a tab bar placed on a surface
        // in app-bar colours: white on white, no compile error, no failure.
        expect(theme.tabBarTheme.labelColor, isNull);
        expect(theme.tabBarTheme.unselectedLabelColor, isNull);
      });
    });
  }

  // The reported bug: labels coloured from the surface roles while sitting on the
  // app bar, which is painted with a different colour entirely.
  group('tab labels on the app bar', () {
    for (final brightness in Brightness.values) {
      testWidgets('are readable in ${brightness.name}', (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(brightness),
          home: DefaultTabController(
            length: 3,
            child: Scaffold(
              appBar: AppBar(
                title: const Text('Молитвослов'),
                bottom: const AppBarTabs(
                    ['Правила', 'Акафисты', 'Тропари дня']),
              ),
              body: const TabBarView(
                  children: [SizedBox(), SizedBox(), SizedBox()]),
            ),
          ),
        ));
        await tester.pumpAndSettle();

        final bar = appBarBackground(brightness);
        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        final context = tester.element(find.byType(TabBar));
        final data = TabBarTheme.of(context);

        expect(tabBar.tabs.length, 3);
        expect(data.labelColor, kAppBarForeground);
        expect(contrastRatio(data.labelColor!, bar),
            greaterThanOrEqualTo(4.5));

        // The unselected label is translucent; flatten it over the bar before
        // measuring, because that is what the eye sees.
        final unselected = Color.alphaBlend(data.unselectedLabelColor!, bar);
        expect(contrastRatio(unselected, bar), greaterThanOrEqualTo(3.0),
            reason: 'unselected labels must stay legible, not vanish');

        for (final label in const ['Правила', 'Акафисты', 'Тропари дня']) {
          expect(find.text(label), findsOneWidget);
        }
      });
    }
  });

  group('liturgical accent', () {
    for (final brightness in Brightness.values) {
      testWidgets('is readable on every background it lands on '
          '(${brightness.name})', (tester) async {
        final measured = await _underTheme(tester, brightness, (context) {
          return (
            accent: liturgicalAccent(context),
            surface: Theme.of(context).colorScheme.surface,
            today: todayCellColor(context),
          );
        });

        // A red-letter day number sits on the plain surface most of the time,
        // and on the filled cell when that day is today. Measuring only the
        // surface would repeat the mistake behind the reported tab-label bug.
        expect(contrastRatio(measured.accent, measured.surface),
            greaterThanOrEqualTo(4.5),
            reason: 'accent on surface in ${brightness.name}');
        expect(contrastRatio(measured.accent, measured.today),
            greaterThanOrEqualTo(4.5),
            reason: "accent on today's cell in ${brightness.name}");
      });

      testWidgets('the great-feast ring is unmistakable (${brightness.name})',
          (tester) async {
        final measured = await _underTheme(tester, brightness, (context) {
          return (
            ring: greatFeastRingColor(context),
            today: todayCellColor(context),
            surface: Theme.of(context).colorScheme.surface,
            onSurface: Theme.of(context).colorScheme.onSurface,
          );
        });

        // A real separation, not mere inequality: the previous version asserted
        // only `great != big`, which would have passed for #EBEBEB vs #EBEBEA.
        expect(contrastRatio(measured.ring, measured.surface),
            greaterThanOrEqualTo(4.5),
            reason: 'a ring nobody can see marks nothing');
        // The ring must also read against today's fill, since a great feast can
        // be today.
        expect(contrastRatio(measured.ring, measured.today),
            greaterThanOrEqualTo(4.5));
        // And the ordinary day number must stay readable on today's fill.
        expect(contrastRatio(measured.onSurface, measured.today),
            greaterThanOrEqualTo(4.5));
      });
    }

    testWidgets('emphasis text is distinguishable from body text',
        (tester) async {
      for (final brightness in Brightness.values) {
        final measured = await _underTheme(tester, brightness, (context) {
          return (
            emphasis: emphasisColor(context),
            onSurface: Theme.of(context).colorScheme.onSurface,
            surface: Theme.of(context).colorScheme.surface,
          );
        });
        // `colorScheme.primary` used to be used here and collapsed onto
        // onSurface (1.01:1 light, identical dark), so the "accent" rendered as
        // plain body text.
        expect(measured.emphasis, isNot(measured.onSurface));
        expect(contrastRatio(measured.emphasis, measured.surface),
            greaterThanOrEqualTo(4.5),
            reason: 'de-emphasised is not the same as unreadable');
      }
    });
  });

  group('content colour remapping', () {
    const baked = '<FONT COLOR=#aa2c2c> <i>Востав от сна</i> </FONT>';

    test('leaves the day theme untouched', () {
      expect(remapContentColors(baked, Brightness.light), baked);
    });

    test('rewrites the baked red for the night theme', () {
      final out = remapContentColors(baked, Brightness.dark);
      expect(out.toLowerCase(), isNot(contains('aa2c2c')));
      expect(out.toLowerCase(), contains('f3adab'));
      // Only the colour changes; the markup and text survive.
      expect(out, contains('<i>Востав от сна</i>'));
      expect(out, contains('<FONT COLOR='));
    });

    test('handles every casing and the named colour', () {
      final out = remapContentColors(
        '<font color="#AA2C2C">a</font><FONT COLOR=aa2c2c>b</FONT>'
        '<font color="red">c</font><font color=RED>d</font>',
        Brightness.dark,
      );
      expect(out.toLowerCase(), isNot(contains('aa2c2c')));
      expect(out.toLowerCase(), isNot(contains('"red"')));
      expect(out.toLowerCase(), isNot(contains('color=red')));
      for (final text in const ['>a<', '>b<', '>c<', '>d<']) {
        expect(out, contains(text));
      }
    });

    test('the night-theme replacement is readable on the night surface', () {
      final surface = buildTheme(Brightness.dark).colorScheme.surface;
      // The raw #aa2c2c measures 2.77:1 here, which is why it needed remapping.
      expect(contrastRatio(kLiturgicalRed, surface), lessThan(4.5));
      expect(contrastRatio(kLiturgicalRedDark, surface),
          greaterThanOrEqualTo(4.5));
    });

    test('does not touch unrelated colours', () {
      const other = '<font color="#123456">x</font>';
      expect(remapContentColors(other, Brightness.dark), other);
    });
  });
}
