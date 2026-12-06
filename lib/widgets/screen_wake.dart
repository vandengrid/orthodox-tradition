import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../settings_controller.dart';

/// The platform call that actually holds or releases the wakelock. Injectable so
/// widget tests can observe the intent without the plugin (which needs a real
/// platform channel). Defaults to [WakelockPlus].
typedef WakelockToggle = Future<void> Function(bool enable);

Future<void> _defaultToggle(bool enable) => WakelockPlus.toggle(enable: enable);

/// Applies the user's "Screen" timeout: keeps the screen awake — overriding a
/// shorter system dim/sleep timeout — for [SettingsController.screenTimeoutMinutes]
/// minutes after the last interaction, then lets it dim as usual.
///
/// A setting of 0 means "follow the system": the wakelock is never held. For a
/// non-zero setting the wakelock is enabled and a timer is (re)armed on every
/// pointer event; when the timer fires the wakelock is released, so the screen
/// is only kept on while the reader is actually using the app. The wakelock is
/// also released when the app is backgrounded and re-armed when it resumes.
///
/// Wraps the whole app (installed in `MaterialApp.builder`) with a translucent
/// [Listener], so any tap/scroll anywhere counts as activity.
class ScreenAwake extends StatefulWidget {
  final Widget child;

  /// Overridable in tests; production uses [WakelockPlus].
  final WakelockToggle toggle;

  const ScreenAwake({
    super.key,
    required this.child,
    this.toggle = _defaultToggle,
  });

  @override
  State<ScreenAwake> createState() => _ScreenAwakeState();
}

class _ScreenAwakeState extends State<ScreenAwake>
    with WidgetsBindingObserver {
  final _settings = SettingsController.instance;
  Timer? _timer;
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settings.addListener(_rearm);
    _rearm();
  }

  @override
  void dispose() {
    _settings.removeListener(_rearm);
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _setWakelock(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Never hold the wakelock while backgrounded; re-arm on return.
    if (state == AppLifecycleState.resumed) {
      _rearm();
    } else {
      _timer?.cancel();
      _setWakelock(false);
    }
  }

  /// (Re)starts the keep-awake window from now. With a 0 (System) setting the
  /// wakelock is released and nothing is scheduled.
  void _rearm() {
    _timer?.cancel();
    final minutes = _settings.screenTimeoutMinutes;
    if (minutes <= 0) {
      _setWakelock(false);
      return;
    }
    _setWakelock(true);
    _timer = Timer(Duration(minutes: minutes), () => _setWakelock(false));
  }

  void _setWakelock(bool enable) {
    if (enable == _enabled) return;
    _enabled = enable;
    // Fire-and-forget; a failed platform call must not crash the UI.
    widget.toggle(enable).catchError(
        (Object e) => debugPrint('STATUS: wakelock toggle failed ($e)'));
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _rearm(),
      onPointerSignal: (_) => _rearm(),
      child: widget.child,
    );
  }
}
