import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/database.dart';
import 'l10n/app_localizations.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'settings_controller.dart';
import 'theme.dart';
import 'user_data_controller.dart';
import 'theme_controller.dart';
import 'util/app_version.dart';
import 'util/demo.dart';
import 'widgets/back_gesture.dart';
import 'widgets/demo_zoom.dart';
import 'widgets/orthodox_cross.dart';
import 'widgets/phone_text_scale.dart';
import 'widgets/screen_wake.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  registerBundledLicenses();
  runApp(const OrthodoxWayApp());
}

/// Upstream project the bundled database content is derived from.
const _upstreamContentUrl =
    'https://github.com/AlexandrKozlovskiy/OrthodoxCalendar';

/// Adds the licences of the bundled, non-package content to Flutter's own
/// license page (`showLicensePage`, opened from О программе → Лицензии), beside
/// the Dart/Flutter package licences the tooling collects by itself:
///
/// - the Open Font Licenses of the bundled fonts (Ponomar for Church Slavonic,
///   Roboto for everything else), as OFL attribution asks;
/// - the Apache License 2.0 of the upstream «Православный календарь» content
///   the database is derived from (Apache-2.0 §4(a) asks for a copy of the
///   licence with every redistribution, and §4(b) for a notice of changes —
///   the notice is in THIRD-PARTY-LICENSES.txt);
/// - THIRD-PARTY-LICENSES.txt itself: every bundled third-party text, icon set
///   and font, with its source and licence.
void registerBundledLicenses() {
  LicenseRegistry.addLicense(() async* {
    final ofl =
        await rootBundle.loadString('assets/fonts/PonomarUnicode-OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Ponomar Unicode'], ofl);

    final robotoOfl = await rootBundle.loadString('assets/fonts/Roboto-OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Roboto'], robotoOfl);

    final apache = await rootBundle.loadString('LICENSES/Apache-2.0.txt');
    yield LicenseEntryWithLineBreaks(
      const ['Православный календарь (Orthodox Calendar)'],
      'The calendar, the Russian and Church Slavonic prayers, the Synodal '
      'Bible and the lives of the saints bundled in this app are derived from '
      '«Православный календарь» (Orthodox Calendar) by Oleksandr Kotyuk — '
      '$_upstreamContentUrl — and were modified by Vandengrid LLC; the changes '
      'are listed in THIRD-PARTY-LICENSES (also on this page).\n\n'
      '$apache',
    );

    final thirdParty = await rootBundle.loadString('THIRD-PARTY-LICENSES.txt');
    yield LicenseEntryWithLineBreaks(
        const ['THIRD-PARTY-LICENSES'], thirdParty);
  });
}

/// Key for the app's navigator, so the mouse back button can pop through it.
///
/// `MaterialApp.builder` runs above the navigator, so a lookup by context there
/// finds nothing — see [BackButtonListenerRegion].
final appNavigatorKey = GlobalKey<NavigatorState>();

class OrthodoxWayApp extends StatelessWidget {
  const OrthodoxWayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // Theme mode and language both change what MaterialApp renders.
      listenable: Listenable.merge(
          [ThemeController.instance, SettingsController.instance]),
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: ThemeController.instance.mode,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // null follows the device; supportedLocales resolves it.
        locale: SettingsController.instance.locale,
        navigatorKey: appNavigatorKey,
        // Wraps the navigator, so the mouse back button works on every screen,
        // and the whole tree in ScreenAwake, which applies the "Screen" timeout
        // (keeping the display on) from any interaction anywhere in the app.
        // DemoZoom only acts in store-screenshot builds (lib/util/demo.dart).
        // PhoneTextScale only acts on iPhones (lib/widgets/phone_text_scale.dart).
        builder: (context, child) => DemoZoom(
          child: PhoneTextScale(
            child: ScreenAwake(
              child: BackButtonListenerRegion(
                navigatorKey: appNavigatorKey,
                child: child ?? const SizedBox(),
              ),
            ),
          ),
        ),
        home: const _Bootstrap(),
      ),
    );
  }
}

/// Inflates the database (first launch) and reads the stored preferences before
/// showing the calendar.
class _Bootstrap extends StatefulWidget {
  const _Bootstrap();

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  // All run behind the splash, in parallel, and under the error screen below —
  // rather than as a bare `await` in `main()`, where a failure would abort
  // before `runApp` and leave an empty window with no way to report it. The
  // splash paints its own fixed colours, so there is no theme flash to avoid.
  late final Future<void> _ready = Future.wait([
    AppDatabase.instance.open(),
    ThemeController.instance.load(),
    SettingsController.instance.load(),
    UserDataController.instance.load(),
    AppVersion.load(),
  ]).then((_) {
    if (!Demo.enabled) return;
    ThemeController.instance.overrideForDemo(
        Demo.theme == 'light' ? ThemeMode.light : ThemeMode.dark);
    SettingsController.instance.overrideForDemo(Demo.lang);
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const _SplashScreen();
        }
        if (snap.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                    AppLocalizations.of(context).loadError('${snap.error}')),
              ),
            ),
          );
        }
        // The calendar is always what loads; the first-run language chooser
        // rides on top of it as a dismissible modal (see [_FirstRunGate]), so a
        // reader who does not understand it can simply close it onto the app.
        return const _FirstRunGate();
      },
    );
  }
}

/// Shows [showOnboardingDialog] once, over the calendar, on the first launch.
///
/// A modal over [HomeScreen] rather than a screen in its place: the reader sees
/// the real app behind it and can dismiss it. Whether to show it is gated on
/// [SettingsController.needsOnboarding]; the modal records itself as shown, so
/// this fires exactly once (see [showOnboardingDialog]).
class _FirstRunGate extends StatefulWidget {
  const _FirstRunGate();

  @override
  State<_FirstRunGate> createState() => _FirstRunGateState();
}

class _FirstRunGateState extends State<_FirstRunGate> {
  @override
  void initState() {
    super.initState();
    if (SettingsController.instance.needsOnboarding) {
      // After the first frame, so there is a Navigator/Overlay to host it and
      // the calendar is painted behind it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && SettingsController.instance.needsOnboarding) {
          showOnboardingDialog(context);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => const HomeScreen();
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: kBrandSurface,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const OrthodoxCross(size: 72, color: Colors.white),
            const SizedBox(height: 16),
            Text(
              l10n.appName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: Colors.white),
            const SizedBox(height: 16),
            Text(
              l10n.splashPreparing,
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}
