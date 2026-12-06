// The mouse back button.
//
// A mouse back button reaches Flutter only as a pointer event with
// `kBackMouseButton` set; nothing consumes it, so it did nothing on Windows.
//
// The first attempt at this looked right and did nothing at all: it was installed
// through `MaterialApp.builder`, whose context sits *above* the navigator it
// wraps (`app.dart`: `builder(context, routing)`), so `Navigator.maybeOf` there
// returned null and the null-guard swallowed every click. These tests drive a
// real button-down event, which is the only way that failure shows up.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/widgets/back_gesture.dart';

/// Presses [buttons] once at the centre of the window.
Future<void> _press(WidgetTester tester, int buttons) async {
  final pointer = TestPointer(1, PointerDeviceKind.mouse, null, buttons);
  await tester.sendEventToBinding(pointer.down(tester.getCenter(
      find.byType(Scaffold).first)));
  await tester.sendEventToBinding(pointer.up());
  await tester.pumpAndSettle();
}

/// The app shell as `main.dart` assembles it: the region installed via
/// `MaterialApp.builder`, popping through the navigator's key.
Widget _app(GlobalKey<NavigatorState> key) => MaterialApp(
      navigatorKey: key,
      builder: (context, child) => BackButtonListenerRegion(
        navigatorKey: key,
        child: child ?? const SizedBox(),
      ),
      home: const Scaffold(body: Center(child: Text('первый'))),
    );

Future<void> _pushSecond(GlobalKey<NavigatorState> key, WidgetTester t) async {
  key.currentState!.push(MaterialPageRoute(
    builder: (_) => const Scaffold(body: Center(child: Text('второй'))),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the back button pops the current route', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    await _pushSecond(key, tester);
    expect(find.text('второй'), findsOneWidget);

    await _press(tester, kBackMouseButton);

    expect(find.text('второй'), findsNothing,
        reason: 'the mouse back button must go back');
    expect(find.text('первый'), findsOneWidget);
  });

  testWidgets('it works from a route pushed on top of another', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    await _pushSecond(key, tester);
    key.currentState!.push(MaterialPageRoute(
      builder: (_) => const Scaffold(body: Center(child: Text('третий'))),
    ));
    await tester.pumpAndSettle();

    await _press(tester, kBackMouseButton);
    expect(find.text('третий'), findsNothing);
    expect(find.text('второй'), findsOneWidget);

    await _press(tester, kBackMouseButton);
    expect(find.text('первый'), findsOneWidget);
  });

  testWidgets('the primary button does not navigate', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    await _pushSecond(key, tester);

    await _press(tester, kPrimaryMouseButton);

    expect(find.text('второй'), findsOneWidget,
        reason: 'an ordinary click must not go back');
  });

  testWidgets('the forward button does not navigate', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    await _pushSecond(key, tester);

    await _press(tester, kForwardMouseButton);

    expect(find.text('второй'), findsOneWidget);
  });

  testWidgets('on the first route it does nothing rather than closing the app',
      (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    expect(key.currentState!.canPop(), isFalse);

    await _press(tester, kBackMouseButton);

    expect(find.text('первый'), findsOneWidget,
        reason: 'popping the last route would close the window');
  });

  testWidgets('it still works after the widget tree above it rebuilds',
      (tester) async {
    // The region lives inside a ListenableBuilder in the real app, so it is
    // rebuilt whenever the theme changes; the key must survive that.
    final key = GlobalKey<NavigatorState>();
    final mode = ValueNotifier(ThemeMode.light);
    addTearDown(mode.dispose);

    await tester.pumpWidget(ValueListenableBuilder<ThemeMode>(
      valueListenable: mode,
      builder: (context, value, _) => MaterialApp(
        navigatorKey: key,
        themeMode: value,
        builder: (context, child) => BackButtonListenerRegion(
          navigatorKey: key,
          child: child ?? const SizedBox(),
        ),
        home: const Scaffold(body: Center(child: Text('первый'))),
      ),
    ));
    await _pushSecond(key, tester);

    mode.value = ThemeMode.dark;
    await tester.pumpAndSettle();

    await _press(tester, kBackMouseButton);
    expect(find.text('второй'), findsNothing);
  });
}
