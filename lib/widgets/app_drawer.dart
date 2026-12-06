import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../l10n/labels.dart';
import '../theme.dart';
import '../theme_controller.dart';
import 'day_night_button.dart';
import 'orthodox_cross.dart';
import '../screens/prayers_screen.dart';
import '../screens/bible_screen.dart';
import '../screens/saints_screen.dart';
import '../screens/holidays_screen.dart';
import '../screens/souls_screen.dart';
import '../screens/posts_screen.dart';
import '../screens/reference_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/about_screen.dart';

/// Navigation drawer mirroring the original app's menu:
/// Календарь, Молитвослов, Библия, Месяцеслов, Праздники,
/// Дни поминовения, Посты, Справочник + Режим День/Ночь, Настройки, О программе.
class AppDrawer extends StatelessWidget {
  /// Called when the user taps "Календарь" (closes drawer, stays on home).
  final VoidCallback onCalendar;
  const AppDrawer({super.key, required this.onCalendar});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: kBrandSurface),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const OrthodoxCross(size: 44, color: Colors.white),
                const SizedBox(height: 8),
                Text(l10n.appName,
                    style: const TextStyle(color: Colors.white, fontSize: 20)),
                Text(l10n.appNameSecondary,
                    style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),
          _section(context, l10n.drawerSectionMain),
          _tile(context, Icons.calendar_month, l10n.navCalendar, onTap: () {
            Navigator.pop(context);
            onCalendar();
          }),
          _nav(context, Icons.menu_book, l10n.navPrayers, const PrayersScreen()),
          _nav(context, Icons.auto_stories, l10n.navBible, const BibleScreen()),
          _nav(context, Icons.search, l10n.navMenologion, const SaintsScreen()),
          // Icons.celebration was a party popper, Icons.no_food a crossed-out
          // fork: both read as secular clip-art next to the rest of the menu.
          _nav(context, Icons.church_outlined, l10n.navHolidays,
              const HolidaysScreen()),
          // The Orthodox cross for the commemoration of the dead — the one
          // entry where the app's own symbol is also the plainest meaning.
          _navLeading(
            context,
            const OrthodoxCross(size: 22),
            l10n.navRemembrance,
            const SoulsScreen(),
          ),
          // An hourglass, not crossed-out cutlery: a fast is a season to be gone
          // through, not a diet. The food glyphs framed it as consumption
          // denied, which is the least of what пост means.
          _nav(context, Icons.hourglass_empty, l10n.navFasts,
              const PostsScreen()),
          _nav(context, Icons.help_outline, l10n.navReference,
              const ReferenceScreen()),
          const Divider(),
          _section(context, l10n.drawerSectionOther),
          const _DayNightTile(),
          _nav(context, Icons.settings, l10n.navSettings,
              const SettingsScreen()),
          _nav(context, Icons.info_outline, l10n.navAbout, const AboutScreen()),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: emphasisColor(context),
                  fontWeight: FontWeight.bold,
                )),
      );

  Widget _tile(BuildContext context, IconData icon, String label,
          {required VoidCallback onTap}) =>
      _tileLeading(context, Icon(icon), label, onTap: onTap);

  /// [_tile] for entries whose leading slot is a drawn glyph rather than a font
  /// icon. Colour comes from the ambient [IconTheme], so it follows the theme
  /// exactly as an [Icon] would.
  Widget _tileLeading(BuildContext context, Widget leading, String label,
          {required VoidCallback onTap}) =>
      ListTile(leading: leading, title: Text(label), onTap: onTap);

  Widget _navLeading(
          BuildContext context, Widget leading, String label, Widget screen) =>
      _tileLeading(context, leading, label, onTap: () {
        Navigator.pop(context);
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
      });

  Widget _nav(BuildContext context, IconData icon, String label, Widget screen) =>
      _tile(context, icon, label, onTap: () {
        Navigator.pop(context);
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => screen));
      });
}

/// "Режим День/Ночь" — flips the app between the day and night themes.
///
/// The drawer intentionally stays open on tap, so the change is visible
/// immediately.
class _DayNightTile extends StatelessWidget {
  const _DayNightTile();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = ThemeController.instance;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return ListTile(
          leading: const Icon(kDayNightIcon),
          title: Text(l10n.themeModeTitle),
          subtitle: Text(themeModeLabel(l10n, controller.mode)),
          onTap: () => controller.toggle(Theme.of(context).brightness),
        );
      },
    );
  }
}
