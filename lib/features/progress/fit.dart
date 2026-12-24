import 'package:material_ui/material_ui.dart';

extension Fit on BuildContext {
  /// Whether words are so large for this screen that things standing side by
  /// side should go one under the other.
  bool get cramped =>
      MediaQuery.sizeOf(this).width / MediaQuery.textScalerOf(this).scale(1) <
      270;
}

/// Keeps words that belong together on one line, such as `9:00 am`.
String glue(String text) => text.replaceAll(' ', '\u00A0');
