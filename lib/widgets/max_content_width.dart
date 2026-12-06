import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Widest that page content is allowed to become.
///
/// On a phone the window is narrower than this, so the constraint never binds
/// and layout is unchanged. On a desktop window it stops lines of text and list
/// rows from stretching across the full width of the screen.
const double kMaxContentWidth = 900;

/// Centres [child] horizontally and caps its width at [maxWidth].
///
/// Wrap the `body:` of a [Scaffold] with this; the app bar deliberately stays
/// full-width, matching how desktop apps present a page inside a wide window.
class MaxContentWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const MaxContentWidth({
    super.key,
    required this.child,
    this.maxWidth = kMaxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // A *tight* width, not a max. `Align` loosens its child's constraints,
        // and a ConstrainedBox only caps the upper bound — so a shrink-wrapping
        // body (any SingleChildScrollView) would size to its content and then
        // get centred, indenting short text into the middle of the window.
        final width = constraints.hasBoundedWidth
            ? math.min(maxWidth, constraints.maxWidth)
            : maxWidth;
        // topCenter rather than center: short content sits at the top of the
        // page instead of floating in the middle of a tall window.
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: width, child: child),
        );
      },
    );
  }
}

/// A [Scaffold] whose [body] is wrapped in [MaxContentWidth].
///
/// Screens use this instead of [Scaffold] so the width cap cannot be forgotten
/// when a screen is added. The app bar stays full-width by design.
class ContentScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? drawer;
  final double maxWidth;

  const ContentScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.drawer,
    this.maxWidth = kMaxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      drawer: drawer,
      // `top: false` because the app bar already sits below the status bar; the
      // sides and bottom matter on notched phones and gesture-nav devices,
      // where content would otherwise run under the cutout or home indicator.
      body: SafeArea(
        top: false,
        child: MaxContentWidth(maxWidth: maxWidth, child: body),
      ),
    );
  }
}
