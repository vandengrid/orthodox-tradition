import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final controller = ThemeController.instance;

  setUp(() {
    controller.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults to following the system', () {
    expect(controller.mode, ThemeMode.system);
  });

  test('load() restores a stored choice', () async {
    SharedPreferences.setMockInitialValues(
        {ThemeController.prefKey: 'dark'});
    await controller.load();
    expect(controller.mode, ThemeMode.dark);
  });

  test('load() falls back to system for a missing or unknown value', () async {
    await controller.load();
    expect(controller.mode, ThemeMode.system);

    SharedPreferences.setMockInitialValues(
        {ThemeController.prefKey: 'sepia'});
    await controller.load();
    expect(controller.mode, ThemeMode.system);
  });

  test('setMode() persists so the choice survives a restart', () async {
    await controller.setMode(ThemeMode.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ThemeController.prefKey), 'light');

    // A fresh load from the same store must come back with the same mode.
    controller.resetForTest();
    await controller.load();
    expect(controller.mode, ThemeMode.light);
  });

  test('setMode() notifies listeners exactly once per real change', () async {
    var calls = 0;
    void listener() => calls++;
    controller.addListener(listener);
    addTearDown(() => controller.removeListener(listener));

    await controller.setMode(ThemeMode.dark);
    expect(calls, 1);

    // Setting the same mode again is not a change.
    await controller.setMode(ThemeMode.dark);
    expect(calls, 1);
  });

  test('toggle() moves away from the brightness on screen', () async {
    // Still on system: the first tap must react to what the user is looking at,
    // not to an arbitrary side.
    await controller.toggle(Brightness.light);
    expect(controller.mode, ThemeMode.dark);

    await controller.toggle(Brightness.dark);
    expect(controller.mode, ThemeMode.light);
  });

  test('every mode round-trips through encode/decode', () {
    for (final mode in ThemeMode.values) {
      expect(ThemeController.decode(ThemeController.encode(mode)), mode);
    }
  });
}
