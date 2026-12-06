import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../settings_controller.dart';
import '../theme.dart';

/// A labelled slider row: leading glyph, title, the current value on the right,
/// and the slider beneath — the shared control used by both the Settings screen
/// and the in-reader settings sheet.
class SettingSlider extends StatelessWidget {
  final Widget leading;
  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String valueLabel;
  final ValueChanged<double> onChanged;

  const SettingSlider({
    super.key,
    required this.leading,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.valueLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          IconTheme.merge(
            data: IconThemeData(color: emphasisColor(context)),
            child: leading,
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: textTheme.titleMedium)),
                    Text(valueLabel,
                        style: textTheme.labelLarge
                            ?.copyWith(color: emphasisColor(context))),
                  ],
                ),
                Slider(
                  value: value,
                  min: min,
                  max: max,
                  divisions: divisions,
                  label: valueLabel,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The reading-area controls — the font-size and line-spacing sliders and the
/// reset-to-defaults button — driven live by [SettingsController]. Reused by the
/// Settings screen's READING section and the in-reader settings sheet.
class ReaderSettingsControls extends StatelessWidget {
  const ReaderSettingsControls({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: SettingsController.instance,
      builder: (context, _) {
        final settings = SettingsController.instance;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SettingSlider(
              leading: const Icon(Icons.format_size),
              title: l10n.settingsReaderFontSize,
              value: settings.readerFontScale,
              min: SettingsController.readerFontScaleMin,
              max: SettingsController.readerFontScaleMax,
              divisions: 16,
              valueLabel: '${(settings.readerFontScale * 100).round()}%',
              onChanged: settings.setReaderFontScale,
            ),
            SettingSlider(
              leading: const Icon(Icons.format_line_spacing),
              title: l10n.settingsReaderLineSpacing,
              value: settings.readerLineHeight,
              min: SettingsController.readerLineHeightMin,
              max: SettingsController.readerLineHeightMax,
              divisions: 11,
              valueLabel: settings.readerLineHeight.toStringAsFixed(1),
              onChanged: settings.setReaderLineHeight,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: settings.readerSettingsAreDefault
                      ? null
                      : settings.resetReaderSettings,
                  icon: const Icon(Icons.restart_alt),
                  label: Text(l10n.settingsReaderReset),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Opens the reading-area settings as a modal bottom sheet, so the reader text
/// stays visible above it and re-renders live as the sliders move (both readers
/// wrap their body in a [ListenableBuilder] on [SettingsController]). A light
/// scrim keeps that text legible while the sheet is open.
Future<void> showReaderSettingsSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    barrierColor: Colors.black.withValues(alpha: 0.08),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(l10n.readerSettingsTitle,
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            const ReaderSettingsControls(),
          ],
        ),
      ),
    ),
  );
}
