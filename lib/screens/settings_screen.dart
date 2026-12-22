import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../theme_controller.dart';
import '../widgets/day_night_button.dart';
import '../widgets/max_content_width.dart';
import '../widgets/reader_settings.dart';

/// Настройки — appearance, language and the calendar's fasting rules.
///
/// Every row is a tile showing its current value and opening a radio picker, so
/// the screen reads as one consistent list. Appearance carries the day/night
/// control (the same choice the drawer exposes, widened to the full
/// Day/Night/System set that a settings screen is the right place for). Language
/// groups the three independent axes: interface, prayers, and Bible.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ContentScaffold(
      appBar: AppBar(title: Text(l10n.navSettings)),
      // Rebuilds on either controller: the theme mode lives in ThemeController,
      // the languages in SettingsController.
      body: ListenableBuilder(
        listenable: Listenable.merge(
            [ThemeController.instance, SettingsController.instance]),
        builder: (context, _) {
          final theme = ThemeController.instance;
          final settings = SettingsController.instance;
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              _SectionHeader(l10n.settingsSectionAppearance),
              _ChoiceTile(
                leading: const Icon(kDayNightIcon),
                title: l10n.themeModeTitle,
                value: themeModeLabel(l10n, theme.mode),
                onTap: () => _pickThemeMode(context, theme, l10n),
              ),
              const Divider(),
              _SectionHeader(l10n.settingsSectionLanguage),
              _ChoiceTile(
                leading: const Icon(Icons.translate),
                title: l10n.settingsInterfaceLanguage,
                value: interfaceLanguageLabel(l10n, settings.interfaceLanguage),
                onTap: () => _pick(
                  context,
                  title: l10n.settingsInterfaceLanguage,
                  options: SettingsController.interfaceOptions,
                  selected: settings.interfaceLanguage,
                  label: (code) => interfaceLanguageLabel(l10n, code),
                  onSelected: settings.setInterfaceLanguage,
                ),
              ),
              _ChoiceTile(
                leading: const Icon(Icons.menu_book),
                title: l10n.settingsPrayersLanguage,
                value: prayersLanguageLabel(l10n, settings.prayersLanguage),
                onTap: () => _pick(
                  context,
                  title: l10n.settingsPrayersLanguage,
                  options: SettingsController.prayersOptions,
                  selected: settings.prayersLanguage,
                  label: (code) => prayersLanguageLabel(l10n, code),
                  onSelected: settings.setPrayersLanguage,
                ),
              ),
              _ChoiceTile(
                leading: const Icon(Icons.auto_stories),
                title: l10n.settingsBibleLanguage,
                value: bibleTranslationLabel(l10n, settings.bibleTranslation),
                onTap: () => _pick(
                  context,
                  title: l10n.settingsBibleLanguage,
                  options: SettingsController.bibleOptions,
                  selected: settings.bibleTranslation,
                  label: (code) => bibleTranslationLabel(l10n, code),
                  onSelected: settings.setBibleTranslation,
                ),
              ),
              const Divider(),
              _SectionHeader(l10n.settingsSectionCalendar),
              _ChoiceTile(
                leading: const Icon(Icons.hourglass_empty),
                title: l10n.settingsFastRule,
                value: fastRuleLabel(l10n, settings.fastRule),
                onTap: () => _pick(
                  context,
                  title: l10n.settingsFastRule,
                  options: SettingsController.fastRuleOptions,
                  selected: settings.fastRule,
                  label: (code) => fastRuleLabel(l10n, code),
                  onSelected: settings.setFastRule,
                ),
              ),
              const Divider(),
              _SectionHeader(l10n.settingsSectionReading),
              _ReaderPreview(
                fontScale: settings.readerFontScale,
                lineHeight: settings.readerLineHeight,
                sample: l10n.settingsReaderPreview,
              ),
              const ReaderSettingsControls(),
              const Divider(),
              _SectionHeader(l10n.settingsSectionScreen),
              SettingSlider(
                leading: const Icon(Icons.brightness_medium),
                title: l10n.settingsScreenTimeout,
                value: settings.screenTimeoutMinutes.toDouble(),
                min: SettingsController.screenTimeoutMin.toDouble(),
                max: SettingsController.screenTimeoutMax.toDouble(),
                divisions: SettingsController.screenTimeoutMax -
                    SettingsController.screenTimeoutMin,
                valueLabel: settings.screenTimeoutMinutes == 0
                    ? l10n.settingsScreenTimeoutSystem
                    : l10n.settingsScreenTimeoutMinutes(
                        settings.screenTimeoutMinutes),
                onChanged: (v) =>
                    settings.setScreenTimeoutMinutes(v.round()),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickThemeMode(
      BuildContext context, ThemeController theme, AppLocalizations l10n) async {
    // Day/Night/System, in the order a reader expects, keyed on ThemeMode so the
    // picker sets exactly what the controller stores.
    const modes = [ThemeMode.light, ThemeMode.dark, ThemeMode.system];
    final picked = await _showRadioDialog<ThemeMode>(
      context,
      title: l10n.themeModeTitle,
      options: modes,
      selected: theme.mode,
      label: (m) => themeModeLabel(l10n, m),
    );
    if (picked != null) await theme.setMode(picked);
  }

  Future<void> _pick(
    BuildContext context, {
    required String title,
    required List<String> options,
    required String selected,
    required String Function(String) label,
    required Future<void> Function(String) onSelected,
  }) async {
    final picked = await _showRadioDialog<String>(
      context,
      title: title,
      options: options,
      selected: selected,
      label: label,
    );
    if (picked != null && picked != selected) await onSelected(picked);
  }
}

/// A radio-list dialog. Returns the chosen option, or null if dismissed.
Future<T?> _showRadioDialog<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required T selected,
  required String Function(T) label,
}) {
  return showDialog<T>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(title),
      children: [
        RadioGroup<T>(
          groupValue: selected,
          onChanged: (value) => Navigator.of(context).pop(value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final option in options)
                RadioListTile<T>(
                  value: option,
                  title: Text(label(option)),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Uppercase section header, matching the drawer and the about page.
class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: emphasisColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                )),
      );
}

/// A settings row: leading glyph, title, current value beneath, and a chevron.
class _ChoiceTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String value;
  final VoidCallback onTap;

  const _ChoiceTile({
    required this.leading,
    required this.title,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
        leading: leading,
        title: Text(title),
        subtitle: Text(value),
        trailing: Icon(Icons.chevron_right, color: emphasisColor(context)),
        onTap: onTap,
      );
}

/// A live sample of the reader body text at the chosen size and spacing, so the
/// sliders can be judged in place. Mirrors the reader's own sizing maths — the
/// baked-in [kContentFontScale] calibration times the user's font multiplier.
class _ReaderPreview extends StatelessWidget {
  final double fontScale;
  final double lineHeight;
  final String sample;

  const _ReaderPreview({
    required this.fontScale,
    required this.lineHeight,
    required this.sample,
  });

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyLarge!;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        sample,
        style: base.copyWith(
          fontSize: (base.fontSize ?? 16) * kContentFontScale * fontScale,
          height: lineHeight,
        ),
      ),
    );
  }
}
