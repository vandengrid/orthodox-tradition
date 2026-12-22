import 'package:flutter/material.dart';

import 'calendar/fast_degree.dart';

/// Liturgical-red accent reused from the original app (`#aa2c2c`).
///
/// The only chromatic colour the *chrome* uses. It marks red-letter days
/// (Sundays and great feasts), where the colour carries meaning.
///
/// Content is a separate matter: the bundled database hard-codes
/// `<FONT COLOR=#aa2c2c>` 32,016 times, so prayer rubrics and holiday lines
/// carry their own red regardless of this palette. [remapContentColors] rewrites
/// those for the night theme, where the raw value is unreadable.
const kLiturgicalRed = Color(0xFFAA2C2C);

/// A small size bump for the reading surfaces — the prayer and Bible body text
/// and the browse lists that lead into them — so the content sits a touch larger
/// than the framework default without disturbing the rest of the chrome.
const double kContentFontScale = 1.06;

/// The widest a dialog grows, Material's recommended dialog width; narrower
/// screens keep the usual side insets.
const double kDialogMaxWidth = 560;

/// Night-theme variant of [kLiturgicalRed].
///
/// Light enough to clear 4.5:1 against both the dark surface and the
/// great-feast cell it can land on; see `test/theme_test.dart`.
const kLiturgicalRedDark = Color(0xFFF3ADAB);

/// When `false`, red-letter days use the normal text colour, so the *chrome*
/// contains no chromatic colour at all.
///
/// This does not touch colours baked into the database content, nor
/// [ColorScheme.error]; it is a chrome switch, not an app-wide one.
const kUseLiturgicalAccent = true;

/// Dark backdrop used by the splash screen and the drawer header.
const kBrandSurface = Color(0xFF101010);

/// Foreground (title, icons, tab labels) of the app bar, in both brightnesses.
const kAppBarForeground = Color(0xFFFFFFFF);

/// Colour for de-emphasised or secondary text: subtitles, drawer section
/// headers, the week-and-tone line, feast dates.
///
/// Deliberately not [ColorScheme.primary]. In a monochrome scheme `primary`
/// collapses onto `onSurface` — 1.01:1 in the day theme and byte-identical in
/// the night theme — so using it as an accent silently renders as plain body
/// text.
Color emphasisColor(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;

/// Accent for red-letter days, resolved for the active brightness.
Color liturgicalAccent(BuildContext context) {
  if (!kUseLiturgicalAccent) {
    return Theme.of(context).colorScheme.onSurface;
  }
  return Theme.of(context).brightness == Brightness.dark
      ? kLiturgicalRedDark
      : kLiturgicalRed;
}

/// Outline marking a великий праздник in the month grid.
///
/// Only the highest rank is marked. `Repository.monthHolidayLevels` derives its
/// middle tier from `ru_big_holiday` being non-empty, and that column is the
/// day's general saints list rather than a rank flag — so the tier came out at
/// **351 of 366** days (one day, 29 February, was neither), which tinted the
/// whole grid and told the reader nothing.
///
/// That derivation is a separate bug, still open: the real rank lives *inside*
/// the column, in the Typikon sigils and the red-and-bold spans, which mark ~154
/// days. Until it is fixed there is no trustworthy middle tier to draw, so the
/// grid shows only the 14 великие праздники, which are derived correctly.
///
/// A ring rather than a fill, because a fill cannot work in the **day** theme:
/// with the accent fixed at `#aa2c2c`, no grey is simultaneously dark enough to
/// be visible against white (≥1.5:1) and light enough to keep the red day number
/// readable on top of it (≥4.5:1) — in the day theme those two requirements have
/// no overlapping solution.
///
/// (The night theme does have solutions, once the accent was lightened to
/// [kLiturgicalRedDark] for the content remap. A ring is still used in both, so
/// the mark does not change shape between themes.) See `test/theme_test.dart`.
Color greatFeastRingColor(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface;

/// Colour of the fast bar in a month-grid cell.
///
/// One hue ramped by strictness, rather than a colour per degree. The degrees are
/// *ordered* — fish permitted is a milder day than oil-only, which is milder than
/// cooked-without-oil — and a ramp shows that ordering where six arbitrary hues
/// would hide it. It also keeps the grid inside the app's single accent instead of
/// scattering colours through a monochrome design.
///
/// Returns `null` for a non-fasting day, which draws no bar at all: 166 of 366
/// days in 2026 are «Поста нет», and marking them would be noise.
Color? fastBarColor(BuildContext context, FastDegree degree) {
  if (!degree.isFast) return null;
  final base = Theme.of(context).brightness == Brightness.dark
      ? kLiturgicalRedDark
      : kLiturgicalRed;
  // Ramped across the fasting degrees only, mildest (fish) to strictest. The
  // floor is 0.40 rather than 0 so the mildest fast is still visible.
  final span = FastDegree.total.index - FastDegree.fish.index;
  final t = (degree.index - FastDegree.fish.index) / span;
  return base.withValues(alpha: 0.40 + 0.60 * t);
}

/// Height of the fast bar under the day number.
///
/// Deliberately small: on a phone a month cell is roughly 45px wide, and the bar
/// has to sit under the number without crowding it.
const double kFastBarHeight = 4;

/// Width of the fast bar, as a fraction of the cell, ramped by strictness.
///
/// Opacity alone was not enough: at 4px tall, three shades of one hue are almost
/// indistinguishable, so рыба, масло and без масла all read as "some fast".
/// Length is legible at any size, and it encodes the same ordering — a stricter
/// day is a longer, darker bar.
double fastBarWidthFactor(FastDegree degree) {
  if (!degree.isFast) return 0;
  final span = FastDegree.total.index - FastDegree.fish.index;
  final t = (degree.index - FastDegree.fish.index) / span;
  return 0.30 + 0.50 * t;
}

/// Background of the cell for today, which is a position marker rather than a
/// liturgical rank — so it reads as a quiet fill and leaves the ring free to mean
/// exactly one thing.
///
/// The fill alone is only ~1.3:1 against the surface, which is below the
/// visibility floor applied to the feast mark, so the cell also carries
/// [todayCellBorderColor]. The fill on its own would be a marker nobody can
/// find, which is the mistake this palette already made once.
Color todayCellColor(BuildContext context) =>
    Theme.of(context).colorScheme.surfaceContainerHighest;

/// Outline that makes today's cell findable. Distinguishable from the great-feast
/// ring by being thinner and lower-contrast — see `kTodayBorderWidth`.
Color todayCellBorderColor(BuildContext context) =>
    Theme.of(context).colorScheme.outline;

/// Stroke width of today's outline.
const kTodayBorderWidth = 1.0;

/// Stroke width of the великий-праздник ring, deliberately heavier than
/// [kTodayBorderWidth] so the two marks never read as the same thing.
const kGreatFeastRingWidth = 2.0;

/// Rewrites colours baked into the database's HTML so they stay readable under
/// the active theme.
///
/// The content hard-codes the liturgical red as `#aa2c2c` (32,016 occurrences)
/// and `color="red"` (480 more). Those were authored for a light background; on
/// the night theme's `#121212` surface `#aa2c2c` measures 2.77:1, well under the
/// 4.5:1 needed for body text — and the spans are not decorative, they carry the
/// prayer rubrics. Under the day theme the string is returned unchanged.
String remapContentColors(String html, Brightness brightness) {
  if (brightness != Brightness.dark) return html;
  final replacement = _hex(kLiturgicalRedDark);
  return html
      .replaceAll(_bakedRed, replacement)
      .replaceAllMapped(_namedRed, (m) => '${m[1]}$replacement');
}

/// `#aa2c2c` in any letter case, with or without the leading `#`.
final _bakedRed = RegExp(r'#?aa2c2c', caseSensitive: false);

/// `color=red`, `color="red"`, `color='red'` — captures everything up to the
/// value so the original quoting is preserved.
final _namedRed = RegExp(r'''(color\s*=\s*["']?)red''', caseSensitive: false);

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Background of the app bar for [brightness].
///
/// Kept separate from [ColorScheme.primary] because the two brightnesses want
/// opposite things from it: a black bar under the day theme, and a near-black
/// (not white) bar under the night theme.
Color appBarBackground(Brightness brightness) =>
    brightness == Brightness.dark ? const Color(0xFF1C1C1C) : kBrandSurface;

ColorScheme _monochromeScheme(Brightness brightness) {
  if (brightness == Brightness.dark) {
    return const ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFFEDEDED),
      onPrimary: Color(0xFF121212),
      primaryContainer: Color(0xFF2E2E2E),
      onPrimaryContainer: Color(0xFFEDEDED),
      secondary: Color(0xFFC4C4C4),
      onSecondary: Color(0xFF121212),
      secondaryContainer: Color(0xFF2A2A2A),
      onSecondaryContainer: Color(0xFFEDEDED),
      surface: Color(0xFF121212),
      onSurface: Color(0xFFEDEDED),
      surfaceContainerLowest: Color(0xFF0D0D0D),
      surfaceContainerLow: Color(0xFF161616),
      surfaceContainer: Color(0xFF1C1C1C),
      surfaceContainerHigh: Color(0xFF232323),
      surfaceContainerHighest: Color(0xFF2A2A2A),
      onSurfaceVariant: Color(0xFFC4C4C4),
      outline: Color(0xFF7A7A7A),
      outlineVariant: Color(0xFF3D3D3D),
      error: Color(0xFFEF9A9A),
      onError: Color(0xFF121212),
      inverseSurface: Color(0xFFEDEDED),
      onInverseSurface: Color(0xFF121212),
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
    );
  }
  return const ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF101010),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE0E0E0),
    onPrimaryContainer: Color(0xFF101010),
    secondary: Color(0xFF3D3D3D),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE8E8E8),
    onSecondaryContainer: Color(0xFF101010),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF121212),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7F7F7),
    surfaceContainer: Color(0xFFF2F2F2),
    surfaceContainerHigh: Color(0xFFECECEC),
    surfaceContainerHighest: Color(0xFFE6E6E6),
    onSurfaceVariant: Color(0xFF454545),
    outline: Color(0xFF8A8A8A),
    outlineVariant: Color(0xFFCFCFCF),
    error: Color(0xFFB00020),
    onError: Color(0xFFFFFFFF),
    inverseSurface: Color(0xFF121212),
    onInverseSurface: Color(0xFFFFFFFF),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
  );
}

ThemeData buildTheme(Brightness brightness) {
  final scheme = _monochromeScheme(brightness);
  final isDark = brightness == Brightness.dark;
  final typography = Typography.material2021(colorScheme: scheme);
  final textTheme = isDark ? typography.white : typography.black;
  final barBackground = appBarBackground(brightness);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    // The bundled Roboto (pubspec.yaml) on every platform, instead of each
    // system's own UI font, so the app and its store screenshots look the same
    // everywhere. Church Slavonic still sets Ponomar explicitly.
    fontFamily: 'Roboto',
    scaffoldBackgroundColor: scheme.surface,
    // Derived from `scheme` on purpose: the default resolution would do the
    // same, but stating it keeps the text colour visible in this file.
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: barBackground,
      foregroundColor: kAppBarForeground,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: kAppBarForeground),
      actionsIconTheme: const IconThemeData(color: kAppBarForeground),
      titleTextStyle: typography.white.titleLarge?.copyWith(
        color: kAppBarForeground,
        fontSize: 20,
      ),
      toolbarTextStyle: typography.white.bodyMedium?.copyWith(
        color: kAppBarForeground,
      ),
    ),
    // No global `tabBarTheme`: the Material 3 defaults are correct for a tab bar
    // on a surface, and the two that live in an AppBar are handled by
    // `AppBarTabs`, which scopes the app-bar colours to itself.
    //
    // Material 3 leaves `titleTextStyle.color` null here, which leaves the tile
    // title depending on ambient defaults; state it explicitly.
    //
    // These are derived from `textTheme` rather than written as bare TextStyles:
    // a theme-level text style *replaces* the default instead of merging with
    // it, so a hand-built TextStyle silently drops the font family and the tile
    // falls back to whatever font the platform hands out.
    listTileTheme: ListTileThemeData(
      titleTextStyle: textTheme.bodyLarge?.copyWith(
        fontSize: 16,
        color: scheme.onSurface,
      ),
      subtitleTextStyle: textTheme.bodyMedium?.copyWith(
        fontSize: 13,
        color: scheme.onSurfaceVariant,
      ),
      iconColor: scheme.onSurfaceVariant,
      textColor: scheme.onSurface,
    ),
    // ExpansionTile wraps its children in an Align that defaults to
    // Alignment.center (expansion_tile.dart:685), so section content was centred
    // in the card no matter what `expandedCrossAxisAlignment` said — that only
    // aligns children *within* the column, which is still centred as a whole.
    // Text content reads from the left, always.
    expansionTileTheme: ExpansionTileThemeData(
      expandedAlignment: Alignment.topLeft,
      collapsedIconColor: scheme.onSurfaceVariant,
      iconColor: scheme.onSurfaceVariant,
      textColor: scheme.onSurface,
      collapsedTextColor: scheme.onSurface,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    // Dialogs size to their content, so a long paragraph (the AI-translation
    // notice, the Bible source note) stretched them across a wide desktop or
    // browser window. Capped at Material's recommended dialog width.
    dialogTheme: const DialogThemeData(
      constraints: BoxConstraints(minWidth: 280, maxWidth: kDialogMaxWidth),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainer,
      surfaceTintColor: Colors.transparent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
  );
}
