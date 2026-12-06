// The ScreenAwake widget applies the "Screen" timeout: it holds the wakelock
// only for a non-zero setting, re-arms on interaction, and releases it when the
// window elapses or the app is backgrounded. The plugin call is injected, so
// this exercises the intent without a platform channel.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:orthodox_way/widgets/screen_wake.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final settings = SettingsController.instance;

  setUp(() {
    settings.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  Future<List<bool>> pumpAwake(WidgetTester tester) async {
    final calls = <bool>[];
    await tester.pumpWidget(ScreenAwake(
      toggle: (enable) async => calls.add(enable),
      child: const SizedBox.expand(),
    ));
    return calls;
  }

  testWidgets('a 0 (System) setting never holds the wakelock', (tester) async {
    final calls = await pumpAwake(tester);
    expect(calls, isEmpty);
  });

  testWidgets('a non-zero setting holds the wakelock and releases it when the '
      'window elapses', (tester) async {
    await settings.setScreenTimeoutMinutes(3);
    final calls = await pumpAwake(tester);
    expect(calls, [true], reason: 'enabled on arm');

    // Just before the window closes it is still held; after it, released.
    await tester.pump(const Duration(minutes: 2, seconds: 59));
    expect(calls, [true]);
    await tester.pump(const Duration(seconds: 2));
    expect(calls, [true, false], reason: 'released when the timer fires');
  });

  testWidgets('interaction re-arms the window, extending the keep-awake time',
      (tester) async {
    await settings.setScreenTimeoutMinutes(1);
    final calls = await pumpAwake(tester);
    expect(calls, [true]);

    // A tap at 50s restarts the 60s window (would otherwise fire at 60s).
    await tester.pump(const Duration(seconds: 50));
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(seconds: 40)); // t=90s: past the old 60s
    expect(calls, [true], reason: 'still held — the tap pushed the deadline out');

    await tester.pump(const Duration(seconds: 25)); // t=115s: past 50s+60s
    expect(calls, [true, false]);
  });

  testWidgets('changing the setting to 0 releases an active wakelock',
      (tester) async {
    await settings.setScreenTimeoutMinutes(2);
    final calls = await pumpAwake(tester);
    expect(calls, [true]);

    await settings.setScreenTimeoutMinutes(0);
    await tester.pump();
    expect(calls, [true, false]);
  });

  testWidgets('backgrounding releases the wakelock; resuming re-arms it',
      (tester) async {
    await settings.setScreenTimeoutMinutes(2);
    final calls = await pumpAwake(tester);
    expect(calls, [true]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(calls, [true, false]);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls, [true, false, true]);
  });
}
