import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Makes the pointer's "back" button pop a route.
///
/// Flutter routes the system back gesture (Android's button/swipe, the browser's
/// back) into [Navigator] for you, but a *mouse* back button arrives only as an
/// ordinary pointer event with [kBackMouseButton] set in `buttons`. Nothing
/// consumes it, so the side button on a mouse did nothing at all on Windows.
///
/// Takes the navigator's key rather than looking the navigator up from its own
/// context: this is installed through `MaterialApp.builder`, and that builder's
/// context sits *above* the navigator it wraps (`app.dart`: `builder(context,
/// routing)` — `routing` is the [Navigator] and `context` is its ancestor). So
/// `Navigator.maybeOf(context)` returns null here, and the first version of this
/// widget silently did nothing on every click.
///
/// Not on the web: there the browser already turns the mouse back button into
/// a history back, which Flutter delivers to the [Navigator] as a pop. Popping
/// here as well went back two screens per click (from a Bible chapter straight
/// past the chapter list to the main screen).
class BackButtonListenerRegion extends StatelessWidget {
  /// The key given to [MaterialApp.navigatorKey].
  final GlobalKey<NavigatorState> navigatorKey;

  final Widget child;

  const BackButtonListenerRegion({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return child;
    return Listener(
      // Down rather than up: the down event is the one carrying the button mask,
      // and pairing press with release would lose the gesture if the pointer
      // moved in between.
      onPointerDown: (event) {
        if (event.buttons & kBackMouseButton == 0) return;

        final navigator = navigatorKey.currentState;
        if (navigator == null) {
          // Loud, because this means the wiring is wrong rather than that there
          // is nowhere to go back to.
          debugPrint('BackButtonListenerRegion: no navigator for '
              '$navigatorKey; the back button cannot work');
          return;
        }
        // Nothing to go back to is a normal state, not a fault: popping the last
        // route would close the window.
        if (navigator.canPop()) navigator.pop();
      },
      child: child,
    );
  }
}
