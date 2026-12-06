import 'package:flutter/material.dart';

import '../theme.dart';

/// A [TabBar] for the `bottom:` slot of an [AppBar].
///
/// Tab colours are scoped here rather than set globally on
/// [ThemeData.tabBarTheme]. The labels sit on the app bar's own background, not
/// on a surface, so they need the app bar foreground — but a global override
/// would silently apply that to a tab bar placed on a surface too, painting
/// white on white with no compile error and no failing test. Scoping keeps the
/// Material defaults correct everywhere else.
class AppBarTabs extends StatelessWidget implements PreferredSizeWidget {
  final List<String> labels;

  const AppBarTabs(this.labels, {super.key});

  @override
  Size get preferredSize => const Size.fromHeight(kTextTabBarHeight);

  @override
  Widget build(BuildContext context) {
    return TabBarTheme(
      data: TabBarThemeData(
        labelColor: kAppBarForeground,
        unselectedLabelColor: kAppBarForeground.withValues(alpha: 0.70),
        indicatorColor: kAppBarForeground,
        dividerColor: Colors.transparent,
      ),
      child: TabBar(
        tabs: [for (final label in labels) Tab(text: label)],
      ),
    );
  }
}
