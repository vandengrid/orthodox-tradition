import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../settings_controller.dart';
import '../theme.dart';
import '../widgets/orthodox_cross.dart';

/// Shows the first-run language chooser as a dismissible modal over the calendar
/// and records that it has been shown.
///
/// A modal rather than a full screen so the reader sees the real app behind it
/// and can dismiss it — the ✕, the scrim, Esc or **Get started** all close it.
///
/// The chooser is recorded as complete the moment it is shown, *before* it is
/// displayed — so it appears at most once ever: dismissing it, or simply
/// restarting the app / reloading the web page, all leave it done and it never
/// returns. The pre-filled defaults, or whatever the reader picks, stand. It
/// only ever reappears if the store is wiped by a reinstall or cleared browser
/// storage. The caller (the bootstrap) only decides *whether* to show it, via
/// [SettingsController.needsOnboarding].
Future<void> showOnboardingDialog(BuildContext context) async {
  await SettingsController.instance.completeOnboarding();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      final maxHeight = MediaQuery.of(context).size.height * 0.9;
      return Dialog(
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 460, maxHeight: maxHeight),
          // Close button in its own top row and the scroll viewport inset from
          // the bottom, so the scrollbar track runs only through the straight
          // middle of the right edge — never into the rounded corners or under
          // the ✕.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 4),
                    child: IconButton(
                      icon: const Icon(Icons.close),
                      iconSize: 22,
                      visualDensity: VisualDensity.compact,
                      tooltip: l10n.commonClose,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: OnboardingView(
                      onDone: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The language-chooser content, shown inside [showOnboardingDialog].
///
/// The three axes come pre-filled with the app's defaults; picking an interface
/// language live-relocalises the view *and* preselects the matching prayers +
/// Bible defaults (the same [SettingsController.setInterfaceLanguage] path the
/// settings screen uses), so a reader who only touches the top row still leaves
/// with a coherent set. Each axis stays independently adjustable here. The
/// **Get started** button calls [onDone] to close the modal; recording that the
/// chooser was shown is the modal's job, not the view's.
class OnboardingView extends StatelessWidget {
  /// Called when the reader taps the affirmative button.
  final VoidCallback onDone;

  const OnboardingView({super.key, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final settings = SettingsController.instance;

    // One width shared by every chip in every group, sized to the widest label
    // so the options stack as an even column that is still narrower than the
    // dialog (not stretched to full width). Recomputed per build so it tracks
    // the interface language, whose labels change length when it is switched.
    final labels = [
      ...SettingsController.interfaceOptions
          .map((c) => interfaceLanguageLabel(l10n, c)),
      ...SettingsController.prayersOptions
          .map((c) => prayersLanguageLabel(l10n, c)),
      ...SettingsController.bibleOptions
          .map((c) => bibleTranslationLabel(l10n, c)),
    ];
    final chipWidth =
        _uniformChipWidth(labels, MediaQuery.textScalerOf(context));

    // Reflects each selection immediately, including the prayers/Bible rows
    // moving when the interface language is picked.
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Cross to the left of the two title lines, so the header is one
          // short row instead of a tall stack — it has to fit on a phone.
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              OrthodoxCross(
                size: 38,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              const SizedBox(width: 12),
              // Flexible so a long name (or a large system font) wraps
              // instead of overflowing a narrow screen.
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.appName,
                      style: textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      l10n.appNameSecondary,
                      style: textTheme.bodySmall
                          ?.copyWith(color: emphasisColor(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.onboardingSubtitle,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall
                ?.copyWith(color: emphasisColor(context), height: 1.3),
          ),
          const SizedBox(height: 16),
          _OptionGroup(
            label: l10n.settingsInterfaceLanguage,
            options: SettingsController.interfaceOptions,
            selected: settings.interfaceLanguage,
            label3: (code) => interfaceLanguageLabel(l10n, code),
            onSelected: settings.setInterfaceLanguage,
            chipWidth: chipWidth,
          ),
          const SizedBox(height: 14),
          _OptionGroup(
            label: l10n.settingsPrayersLanguage,
            options: SettingsController.prayersOptions,
            selected: settings.prayersLanguage,
            label3: (code) => prayersLanguageLabel(l10n, code),
            onSelected: settings.setPrayersLanguage,
            chipWidth: chipWidth,
          ),
          const SizedBox(height: 14),
          _OptionGroup(
            label: l10n.settingsBibleLanguage,
            options: SettingsController.bibleOptions,
            selected: settings.bibleTranslation,
            label3: (code) => bibleTranslationLabel(l10n, code),
            onSelected: settings.setBibleTranslation,
            chipWidth: chipWidth,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: onDone,
            style: FilledButton.styleFrom(
              padding:
                  const EdgeInsets.symmetric(horizontal: 48, vertical: 11),
            ),
            child: Text(l10n.onboardingContinue),
          ),
        ],
      ),
    );
  }
}

/// Font size of an option-chip label; shared by the renderer and the width
/// measurement so the computed [_uniformChipWidth] matches what is drawn.
const double _chipFontSize = 14;

/// Room kept clear on each side of a chip's label for the check overlaid on the
/// left (the 18px icon and a gap) — on both sides, so the label stays centred.
const double _checkClearance = 22;

/// The single width shared by every option chip: the widest label plus room for
/// the horizontal padding and the leading check, capped so the column stays
/// clearly narrower than the page rather than stretching to full width.
///
/// Measured with the device's text scaling ([scaler]), because the label is
/// drawn with it: measuring at the base size under-counts on a phone with a
/// larger system font, and a label wider than its chip ran under the check.
double _uniformChipWidth(List<String> labels, TextScaler scaler) {
  var widest = 0.0;
  for (final label in labels) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        // Measure the heavier selected weight, so the longest label still fits
        // once it is picked and turns bold.
        style: const TextStyle(
            fontSize: _chipFontSize, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    widest = math.max(widest, painter.width);
  }
  // 14px padding each side, the check clearance on each side, plus a little
  // slack for font-metric differences from the rendered face.
  final width = widest + 2 * 14 + 2 * _checkClearance + 4;
  return math.min(width, 360);
}

/// A labelled group for one language axis: the options stacked one per line, all
/// at the shared [chipWidth] so every chip across every group is the same width
/// — an even column that is still narrower than the page, not a full-width list.
class _OptionGroup extends StatelessWidget {
  final String label;
  final List<String> options;
  final String selected;
  final String Function(String) label3;
  final Future<void> Function(String) onSelected;
  final double chipWidth;

  const _OptionGroup({
    required this.label,
    required this.options,
    required this.selected,
    required this.label3,
    required this.onSelected,
    required this.chipWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            label.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: emphasisColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
          ),
        ),
        for (final code in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              width: chipWidth,
              child: _OptionChip(
                text: label3(code),
                selected: code == selected,
                // A no-op re-select is harmless (the setters short-circuit), so
                // there is no need to guard the already-selected chip.
                onTap: () => onSelected(code),
              ),
            ),
          ),
      ],
    );
  }
}

/// A single option chip, sized by its parent [SizedBox]: filled with the primary
/// colour and marked with a check when selected, a bordered surface chip when
/// not — the selection reads clearly in the monochrome palette without relying
/// on colour.
class _OptionChip extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _OptionChip({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? scheme.primary : scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          // Check overlaid on the left with the label centred, so selecting a
          // chip never shifts the label and every chip lines up identically.
          // The label keeps clear of the check on both sides and, if the chip
          // is capped narrower than the label, shrinks to fit rather than
          // running under the check.
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: _checkClearance),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      color: fg,
                      fontSize: _chipFontSize,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  left: 0,
                  child: Icon(Icons.check_rounded, size: 18, color: fg),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
