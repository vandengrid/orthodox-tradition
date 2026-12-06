import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthodox_way/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final controller = SettingsController.instance;

  setUp(() {
    controller.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults: system interface, civil prayers, Synodal Bible', () {
    expect(controller.interfaceLanguage, 'system');
    expect(controller.prayersLanguage, 'ru');
    expect(controller.bibleTranslation, 'synodal');
    // system → null locale, so MaterialApp follows the device.
    expect(controller.locale, isNull);
  });

  test('locale getter maps the concrete choices', () async {
    await controller.setInterfaceLanguage('ru');
    expect(controller.locale, const Locale('ru'));
    await controller.setInterfaceLanguage('en');
    expect(controller.locale, const Locale('en'));
    await controller.setInterfaceLanguage('system');
    expect(controller.locale, isNull);
  });

  test('load() restores every stored choice', () async {
    SharedPreferences.setMockInitialValues({
      SettingsController.interfaceKey: 'en',
      SettingsController.prayersKey: 'cs',
      SettingsController.bibleKey: 'synodal',
    });
    await controller.load();
    expect(controller.interfaceLanguage, 'en');
    expect(controller.prayersLanguage, 'cs');
    expect(controller.bibleTranslation, 'synodal');
  });

  group('unset content languages follow the interface', () {
    Locale device = const Locale('ru');
    setUp(() => SettingsController.deviceLocale = () => device);
    tearDown(() => SettingsController.deviceLocale =
        () => PlatformDispatcher.instance.locale);

    test('missing or unknown values fall back — Russian device', () async {
      device = const Locale('ru');
      SharedPreferences.setMockInitialValues({
        SettingsController.interfaceKey: 'klingon',
        SettingsController.prayersKey: 'latin',
      });
      await controller.load();
      expect(controller.interfaceLanguage, 'system');
      expect(controller.prayersLanguage, 'ru');
      expect(controller.bibleTranslation, 'synodal');
    });

    test('an English device opens the Jordanville prayers and Brenton/KJV', () async {
      device = const Locale('en', 'US');
      SharedPreferences.setMockInitialValues({});
      await controller.load();
      expect(controller.interfaceLanguage, 'system');
      expect(controller.prayersLanguage, 'jv');
      expect(controller.bibleTranslation, 'brenton_kjv');
    });

    test('an explicit interface leads over the device', () async {
      device = const Locale('en', 'US');
      SharedPreferences.setMockInitialValues({
        SettingsController.interfaceKey: 'ru',
      });
      await controller.load();
      expect(controller.prayersLanguage, 'ru');
      expect(controller.bibleTranslation, 'synodal');
    });

    test('a stored choice always wins', () async {
      device = const Locale('en', 'US');
      SharedPreferences.setMockInitialValues({
        SettingsController.prayersKey: 'cs',
        SettingsController.bibleKey: 'synodal',
      });
      await controller.load();
      expect(controller.prayersLanguage, 'cs');
      expect(controller.bibleTranslation, 'synodal');
    });

    test('a device in neither language falls back to Russian', () async {
      device = const Locale('de');
      SharedPreferences.setMockInitialValues({});
      await controller.load();
      expect(controller.prayersLanguage, 'ru');
      expect(controller.bibleTranslation, 'synodal');
    });
  });

  test('setters persist so choices survive a restart', () async {
    await controller.setInterfaceLanguage('en');
    await controller.setPrayersLanguage('cs');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(SettingsController.interfaceKey), 'en');
    expect(prefs.getString(SettingsController.prayersKey), 'cs');

    controller.resetForTest();
    await controller.load();
    expect(controller.interfaceLanguage, 'en');
    expect(controller.prayersLanguage, 'cs');
  });

  test('an unknown value is refused rather than stored', () async {
    var calls = 0;
    void listener() => calls++;
    controller.addListener(listener);
    addTearDown(() => controller.removeListener(listener));

    await controller.setInterfaceLanguage('sindarin');
    expect(controller.interfaceLanguage, 'system',
        reason: 'an unsupported code must not take effect');
    expect(calls, 0, reason: 'and must not notify');
  });

  test('setting the same value again is not a change', () async {
    await controller.setPrayersLanguage('cs');
    var calls = 0;
    void listener() => calls++;
    controller.addListener(listener);
    addTearDown(() => controller.removeListener(listener));

    await controller.setPrayersLanguage('cs');
    expect(calls, 0);
  });

  group('first-run onboarding flag', () {
    test('needsOnboarding is true by default and false once completed',
        () async {
      expect(controller.needsOnboarding, isTrue);
      await controller.completeOnboarding();
      expect(controller.needsOnboarding, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(SettingsController.onboardingKey), isTrue);
    });

    test('the completed flag survives a restart', () async {
      SharedPreferences.setMockInitialValues({
        SettingsController.onboardingKey: true,
      });
      await controller.load();
      expect(controller.needsOnboarding, isFalse);
    });

    test('a fresh store leaves onboarding pending', () async {
      SharedPreferences.setMockInitialValues({});
      await controller.load();
      expect(controller.needsOnboarding, isTrue);
    });

    test('completing again is a no-op that does not re-notify', () async {
      await controller.completeOnboarding();
      var calls = 0;
      void listener() => calls++;
      controller.addListener(listener);
      addTearDown(() => controller.removeListener(listener));

      await controller.completeOnboarding();
      expect(calls, 0);
    });
  });

  group('reading preferences', () {
    test('defaults, and getters report them', () {
      expect(controller.readerFontScale,
          SettingsController.readerFontScaleDefault);
      expect(controller.readerLineHeight,
          SettingsController.readerLineHeightDefault);
      expect(controller.readerSettingsAreDefault, isTrue);
    });

    test('setters apply, clamp to range, and flip the "is default" flag',
        () async {
      await controller.setReaderFontScale(1.25);
      expect(controller.readerFontScale, 1.25);
      expect(controller.readerSettingsAreDefault, isFalse);

      // Out-of-range values are clamped, not rejected.
      await controller.setReaderFontScale(99);
      expect(controller.readerFontScale, SettingsController.readerFontScaleMax);
      await controller.setReaderLineHeight(0);
      expect(
          controller.readerLineHeight, SettingsController.readerLineHeightMin);
    });

    test('reset restores both defaults', () async {
      await controller.setReaderFontScale(1.4);
      await controller.setReaderLineHeight(2.0);
      await controller.resetReaderSettings();
      expect(controller.readerSettingsAreDefault, isTrue);
    });

    test('values survive a reload, and a corrupt/absent store falls back',
        () async {
      await controller.setReaderFontScale(1.3);
      await controller.setReaderLineHeight(1.8);
      await pumpEventQueue();

      controller.resetForTest();
      await controller.load();
      expect(controller.readerFontScale, 1.3);
      expect(controller.readerLineHeight, 1.8);
    });

    test('an unreadable value loads as the default', () async {
      SharedPreferences.setMockInitialValues({
        SettingsController.readerFontKey: double.nan,
      });
      await controller.load();
      expect(controller.readerFontScale,
          SettingsController.readerFontScaleDefault);
    });
  });

  group('screen-timeout override', () {
    test('defaults to 0 (follow the system)', () {
      expect(controller.screenTimeoutMinutes,
          SettingsController.screenTimeoutDefault);
      expect(controller.screenTimeoutMinutes, 0);
    });

    test('setter applies, clamps to range, and persists', () async {
      await controller.setScreenTimeoutMinutes(3);
      expect(controller.screenTimeoutMinutes, 3);

      // Out-of-range values are clamped, not rejected.
      await controller.setScreenTimeoutMinutes(99);
      expect(controller.screenTimeoutMinutes,
          SettingsController.screenTimeoutMax);
      await controller.setScreenTimeoutMinutes(-5);
      expect(controller.screenTimeoutMinutes,
          SettingsController.screenTimeoutMin);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(SettingsController.screenTimeoutKey),
          SettingsController.screenTimeoutMin);
    });

    test('the same value again does not notify', () async {
      await controller.setScreenTimeoutMinutes(2);
      var calls = 0;
      void listener() => calls++;
      controller.addListener(listener);
      addTearDown(() => controller.removeListener(listener));
      await controller.setScreenTimeoutMinutes(2);
      expect(calls, 0);
    });

    test('value survives a reload; a missing store falls back to 0', () async {
      await controller.setScreenTimeoutMinutes(4);
      await pumpEventQueue();
      controller.resetForTest();
      await controller.load();
      expect(controller.screenTimeoutMinutes, 4);

      SharedPreferences.setMockInitialValues({});
      controller.resetForTest();
      await controller.load();
      expect(controller.screenTimeoutMinutes, 0);
    });
  });

  test('every interface option maps to a valid locale-or-null', () {
    for (final code in SettingsController.interfaceOptions) {
      // No throw, and only the concrete ones produce a Locale.
      final expectedNull = code == 'system';
      controller.resetForTest();
      controller.setInterfaceLanguage(code);
      expect(controller.locale == null, expectedNull, reason: code);
    }
  });
}
