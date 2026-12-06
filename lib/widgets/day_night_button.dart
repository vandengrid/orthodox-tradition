import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../theme_controller.dart';

/// The one glyph used for "Режим День/Ночь", in the app bar and in the drawer.
///
/// A half-filled disc, matching the original app's `ic_action_day_night`, and
/// deliberately *not* a crescent: `Icons.dark_mode`, `Icons.brightness_2` and
/// `Icons.brightness_3` are all crescent moons — the symbol this app removed
/// from the header and splash on purpose. Never reintroduce one here.
const IconData kDayNightIcon = Icons.contrast;

/// App-bar button that flips the day/night theme.
///
/// Mirrors the original app, where "Режим День/Ночь" is an always-visible action
/// rather than only a menu entry.
class DayNightButton extends StatelessWidget {
  const DayNightButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) => IconButton(
        tooltip: '${l10n.themeModeTitle} — '
            '${themeModeLabel(l10n, ThemeController.instance.mode)}',
        icon: const Icon(kDayNightIcon),
        onPressed: () =>
            ThemeController.instance.toggle(Theme.of(context).brightness),
      ),
    );
  }
}
