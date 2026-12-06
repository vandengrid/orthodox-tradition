import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/widgets/max_content_width.dart';
import 'package:orthodox_way/widgets/reader_scroll_view.dart';

void main() {
  const textKey = Key('text');

  Future<ScrollController> pumpReader(WidgetTester tester,
      {Size size = const Size(400, 600)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ReaderScrollView(
          controller: controller,
          child: const SizedBox(key: textKey, height: 4000),
        ),
      ),
    ));
    return controller;
  }

  // The scroll thumb is the only thing painted under the RawScrollbar (the
  // child is an empty box), so "paints an rrect" == "the thumb is visible".
  Finder thumb() => find.byType(RawScrollbar);

  testWidgets('hidden at rest', (tester) async {
    await pumpReader(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(thumb(), isNot(paints..rrect()));
  });

  testWidgets('shown on scroll, lingers 3 s after it stops, then fades',
      (tester) async {
    final controller = await pumpReader(tester);

    controller.jumpTo(500); // start + update + end notifications
    await tester.pump();
    await tester.pump(kReaderScrollbarFade); // fade-in completes
    expect(thumb(), paints..rrect());

    // Just short of the linger: still there.
    await tester.pump(kReaderScrollbarLinger -
        kReaderScrollbarFade -
        const Duration(milliseconds: 100));
    expect(thumb(), paints..rrect());

    // Past the linger and the fade-out: gone.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(kReaderScrollbarFade);
    expect(thumb(), isNot(paints..rrect()));
  });

  testWidgets('hovering does not reveal it', (tester) async {
    await pumpReader(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(396, 20));
    await mouse.moveTo(const Offset(396, 40));
    await tester.pump(const Duration(seconds: 1));
    expect(thumb(), isNot(paints..rrect()));
  });

  testWidgets('the default desktop scrollbar is switched off underneath',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await pumpReader(tester);
      expect(find.byType(RawScrollbar), findsOneWidget);
      expect(find.byType(Scrollbar), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('wide window: thumb at the window edge, text column capped',
      (tester) async {
    await pumpReader(tester, size: const Size(1600, 900));
    expect(tester.getSize(find.byType(RawScrollbar)).width, 1600);
    // kMaxContentWidth minus the 16 px padding on each side, centred.
    expect(tester.getSize(find.byKey(textKey)).width, kMaxContentWidth - 32);
    expect(tester.getCenter(find.byKey(textKey)).dx, 800);
  });

  test('thickness is a single fixed constant', () {
    expect(kReaderScrollbarThickness, 4);
    expect(kReaderScrollbarLinger, const Duration(seconds: 3));
  });
}
