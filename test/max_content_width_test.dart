import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/theme.dart';
import 'package:orthodox_way/widgets/max_content_width.dart';

/// Renders [child] inside a window of [size] logical pixels.
Future<void> _pumpAt(
  WidgetTester tester,
  Size size,
  Widget child,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(Brightness.light),
    home: child,
  ));
  await tester.pump();
}

void main() {
  const marker = Key('content');

  testWidgets('caps content width on a wide desktop window', (tester) async {
    await _pumpAt(
      tester,
      const Size(1600, 900),
      const ContentScaffold(
        body: SizedBox.expand(child: ColoredBox(color: Colors.black, key: marker)),
      ),
    );

    expect(tester.getSize(find.byKey(marker)).width, kMaxContentWidth);
  });

  testWidgets('centres the capped content horizontally', (tester) async {
    const windowWidth = 1600.0;
    await _pumpAt(
      tester,
      const Size(windowWidth, 900),
      const ContentScaffold(
        body: SizedBox.expand(child: ColoredBox(color: Colors.black, key: marker)),
      ),
    );

    final rect = tester.getRect(find.byKey(marker));
    final leftGutter = rect.left;
    final rightGutter = windowWidth - rect.right;
    expect(leftGutter, moreOrLessEquals(rightGutter, epsilon: 0.5));
    expect(leftGutter, greaterThan(0));
  });

  testWidgets('leaves a phone-width window alone', (tester) async {
    const windowWidth = 400.0;
    await _pumpAt(
      tester,
      const Size(windowWidth, 800),
      const ContentScaffold(
        body: SizedBox.expand(child: ColoredBox(color: Colors.black, key: marker)),
      ),
    );

    // Narrower than the cap, so the constraint must not bind at all.
    expect(tester.getSize(find.byKey(marker)).width, windowWidth);
  });

  testWidgets('the app bar stays full width', (tester) async {
    const windowWidth = 1600.0;
    await _pumpAt(
      tester,
      const Size(windowWidth, 900),
      ContentScaffold(
        appBar: AppBar(title: const Text('Молитвослов')),
        body: const SizedBox.expand(),
      ),
    );

    expect(tester.getSize(find.byType(AppBar)).width, windowWidth);
  });

  testWidgets('short content sits at the top, not floating mid-window',
      (tester) async {
    await _pumpAt(
      tester,
      const Size(1600, 900),
      const ContentScaffold(
        body: SizedBox(height: 40, child: ColoredBox(color: Colors.black, key: marker)),
      ),
    );

    expect(tester.getRect(find.byKey(marker)).top, 0);
  });

  // Regression: `Align` loosens its child's constraints and a ConstrainedBox
  // only caps the upper bound, so a shrink-wrapping body sized itself to its
  // content and then got centred — indenting a short line of text into the
  // middle of the window, on desktop *and* on a phone.
  testWidgets('a shrink-wrapping body fills the capped column',
      (tester) async {
    const windowWidth = 1400.0;
    await _pumpAt(
      tester,
      const Size(windowWidth, 900),
      const ContentScaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text('Жезл - см. посох.', key: marker)],
          ),
        ),
      ),
    );

    // The invariant that broke: the scroll view sized itself to its content
    // (~152px for this string) instead of to the cap, and was then centred.
    expect(tester.getSize(find.byType(SingleChildScrollView)).width,
        kMaxContentWidth);

    // So the text starts one padding in from the capped column's left edge,
    // not adrift in the middle of the window.
    const gutter = (windowWidth - kMaxContentWidth) / 2;
    expect(tester.getRect(find.byKey(marker)).left, gutter + 16);
  });

  testWidgets('a shrink-wrapping body is left-aligned on a phone too',
      (tester) async {
    await _pumpAt(
      tester,
      const Size(400, 800),
      const ContentScaffold(
        body: SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text('Инокиня - монахиня.', key: marker)],
          ),
        ),
      ),
    );

    expect(tester.getRect(find.byKey(marker)).left, 16);
  });

  testWidgets('a body with an Expanded child still fills the height',
      (tester) async {
    await _pumpAt(
      tester,
      const Size(1600, 900),
      const ContentScaffold(
        body: Column(
          children: [
            SizedBox(height: 50),
            Expanded(child: ColoredBox(color: Colors.black, key: marker)),
          ],
        ),
      ),
    );

    expect(tester.getSize(find.byKey(marker)).height, 850);
  });
}
