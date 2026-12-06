import 'package:flutter/widgets.dart';
import 'package:orthodox_way/l10n/app_localizations.dart';

/// Localization wiring for widget tests.
///
/// Pinned to Russian: the test host runs under en_US, and without an explicit
/// locale every assertion on a Russian string would resolve to English and
/// fail. Russia is also the app's primary language, so this exercises the
/// default experience.
const testLocale = Locale('ru');

List<LocalizationsDelegate<dynamic>> get testL10nDelegates =>
    AppLocalizations.localizationsDelegates;

List<Locale> get testSupportedLocales => AppLocalizations.supportedLocales;
