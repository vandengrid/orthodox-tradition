import 'package:flutter/material.dart';

import 'max_content_width.dart';

/// Thickness of the reader scroll thumb, in logical pixels. It never changes:
/// no hover growth, no drag growth, the same in every reader.
const double kReaderScrollbarThickness = 4;

/// How long the thumb stays visible after scrolling stops.
const Duration kReaderScrollbarLinger = Duration(seconds: 3);

/// How long the thumb takes to fade out once [kReaderScrollbarLinger] elapses.
const Duration kReaderScrollbarFade = Duration(milliseconds: 300);

/// The scrollable body of every reading pane (prayers, saints' lives, the Bible,
/// the calendar readings).
///
/// It shows one slim overlay scroll thumb, in the same style on every platform:
///
/// * a thin rounded pill of fixed [kReaderScrollbarThickness], with no track;
/// * hidden at rest, shown while the text scrolls, and faded out
///   [kReaderScrollbarLinger] after the scrolling stops (hovering does not
///   reveal it);
/// * draggable while visible.
///
/// The platform's default scrollbar (the wide desktop one that grows on hover)
/// is switched off underneath it, so only this thumb ever shows.
///
/// The scroll area spans the full width of the pane, so on a wide desktop
/// window the thumb sits at the window edge and the mouse wheel works over the
/// margins too, while the text itself stays capped at [maxWidth] and centred
/// (the same column [ContentScaffold] gives the other screens). Screens using
/// this pass `maxWidth: double.infinity` to their [ContentScaffold].
class ReaderScrollView extends StatefulWidget {
  final Widget child;

  /// An external controller (e.g. for restoring a saved scroll position).
  /// When null the widget owns one.
  final ScrollController? controller;

  final EdgeInsetsGeometry padding;
  final double maxWidth;

  const ReaderScrollView({
    super.key,
    required this.child,
    this.controller,
    this.padding = const EdgeInsets.all(16),
    this.maxWidth = kMaxContentWidth,
  });

  @override
  State<ReaderScrollView> createState() => _ReaderScrollViewState();
}

class _ReaderScrollViewState extends State<ReaderScrollView> {
  ScrollController? _own;

  ScrollController get _controller =>
      widget.controller ?? (_own ??= ScrollController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: RawScrollbar(
        controller: _controller,
        thumbVisibility: false,
        trackVisibility: false,
        thickness: kReaderScrollbarThickness,
        radius: const Radius.circular(kReaderScrollbarThickness / 2),
        thumbColor: scheme.onSurface.withValues(alpha: 0.35),
        minThumbLength: 32,
        crossAxisMargin: 3,
        mainAxisMargin: 4,
        timeToFade: kReaderScrollbarLinger,
        fadeDuration: kReaderScrollbarFade,
        child: SingleChildScrollView(
          controller: _controller,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxWidth),
              child: SizedBox(
                width: double.infinity,
                child: Padding(padding: widget.padding, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
