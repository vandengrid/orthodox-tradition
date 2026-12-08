// iPhones draw a point physically ~15% smaller than the Android reference draws
// a dp, so PhoneTextScale scales text on iPhones only, on top of the user's own
// text-size setting.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/screens/about_screen.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/widgets/phone_text_scale.dart';

import 'support/l10n.dart';

/// The text scaler PhoneTextScale hands to its subtree, for a [size] screen on
/// the test variant's platform whose own setting is [system].
Future<TextScaler> _scalerFor(WidgetTester tester,
    {required Size size, TextScaler system = TextScaler.noScaling}) async {
  late TextScaler seen;
  await tester.pumpWidget(MediaQuery(
    data: MediaQueryData(size: size, textScaler: system),
    child: PhoneTextScale(
      child: Builder(builder: (context) {
        seen = MediaQuery.textScalerOf(context);
        return const SizedBox();
      }),
    ),
  ));
  return seen;
}

void main() {
  testWidgets('an iPhone draws text 15% larger', (tester) async {
    final s = await _scalerFor(tester, size: const Size(393, 852));
    expect(s.scale(14), closeTo(14 * kIPhoneTextScale, 1e-9));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('it multiplies the user\'s own text size, not replaces it',
      (tester) async {
    final s = await _scalerFor(tester,
        size: const Size(440, 956), system: const TextScaler.linear(1.3));
    expect(s.scale(14), closeTo(14 * 1.3 * kIPhoneTextScale, 1e-9));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('an iPad is left alone', (tester) async {
    final s = await _scalerFor(tester, size: const Size(1032, 1376));
    expect(s.scale(14), 14);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Android and desktop are left alone', (tester) async {
    final s = await _scalerFor(tester, size: const Size(384, 823));
    expect(s.scale(14), 14);
  },
      variant: TargetPlatformVariant(const {
        TargetPlatform.android,
        TargetPlatform.windows,
        TargetPlatform.macOS,
      }));

  testWidgets('the About page fits an iPhone 15 at the larger text',
      (tester) async {
    // iPhone 15 width; tall so the whole lazy list is built. An overflow is
    // reported to FlutterError, which fails the test.
    tester.view.physicalSize = const Size(393, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.dark),
      localizationsDelegates: testL10nDelegates,
      supportedLocales: testSupportedLocales,
      locale: testLocale,
      builder: (context, child) => PhoneTextScale(child: child!),
      home: const AboutScreen(version: '1.0.0'),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
