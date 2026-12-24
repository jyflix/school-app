import 'package:material_ui/material_ui.dart';

/// Something wide enough to crowd the title of a list row. With large text the
/// row puts it under the title instead of beside it.
abstract interface class Roomy {}

extension LargeText on BuildContext {
  /// True when the phone's text is set well above its normal size.
  bool get largeText => MediaQuery.textScalerOf(this).scale(1) >= 1.25;

  /// Whether words are so large for this screen that things standing side by
  /// side should go one under the other.
  bool get cramped =>
      MediaQuery.sizeOf(this).width / MediaQuery.textScalerOf(this).scale(1) <
      270;
}
