import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// How much larger text is drawn on an iPhone.
///
/// Font sizes are logical units, and an iPhone's point is physically smaller
/// than an Android phone's dp: an iPhone 15 or Pro Max draws about 153 pt per
/// inch (460 ppi at 3x), a Galaxy S23 Ultra at its default display size about
/// 133 dp per inch (1080 px across 2.88 in, 2.8125 px per dp). The same 14-unit
/// text was therefore ~15% smaller on an iPhone than on the Android reference,
/// visibly so side by side. iPads draw ~132 pt per inch (264 ppi at 2x), the
/// same as the Android reference, so they are left alone.
const double kIPhoneTextScale = 1.15;

/// Phones are narrower than this on their shortest side; iPads are wider.
const double _kTabletShortestSide = 600;

/// Scales every text on an iPhone by [kIPhoneTextScale], on top of the user's
/// own text-size setting (Dynamic Type), so the app reads at the same physical
/// size as on an Android phone. Every other device passes [child] through
/// untouched. Only text grows; icons and spacing keep their sizes.
class PhoneTextScale extends StatelessWidget {
  const PhoneTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return child;
    final mq = MediaQuery.of(context);
    if (mq.size.shortestSide >= _kTabletShortestSide) return child;
    return MediaQuery(
      data: mq.copyWith(
        textScaler: ScaledTextScaler(mq.textScaler, kIPhoneTextScale),
      ),
      child: child,
    );
  }
}

/// [base] (the system's text scaling, possibly nonlinear) times [factor].
@immutable
class ScaledTextScaler extends TextScaler {
  const ScaledTextScaler(this.base, this.factor);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  @Deprecated('Use scale() instead.')
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is ScaledTextScaler && other.base == base && other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);

  @override
  String toString() => '$base x $factor';
}
