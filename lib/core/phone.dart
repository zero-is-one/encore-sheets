import 'package:flutter/widgets.dart';

/// Whether the screen is a phone's, by its size: layouts that give up room
/// or move things to fit a phone go by these. Tablets, of any size and held
/// either way, are never one; a window made as small as a phone is.
abstract final class PhoneScreen {
  /// Narrower than the smallest tablet held upright.
  static const uprightBelow = 600.0;

  /// Lower than any tablet held sideways; phones are 320 to 440 high.
  static const sidewaysBelow = 480.0;

  /// A phone held upright: little width.
  static bool upright(BuildContext context) =>
      MediaQuery.widthOf(context) < uprightBelow;

  /// A phone held sideways: little height, with width to use instead.
  static bool sideways(BuildContext context) =>
      MediaQuery.heightOf(context) < sidewaysBelow && !upright(context);

  /// A phone either way.
  static bool either(BuildContext context) =>
      upright(context) || sideways(context);
}
