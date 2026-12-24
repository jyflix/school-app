import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The app's text styles. Read them with `context.type`.
///
/// Gabarito carries headings and numbers. Atkinson Hyperlegible, drawn for
/// low-vision readers, carries everything people actually read.
@immutable
class AppType extends ThemeExtension<AppType> {
  const AppType({
    required this.hero,
    required this.display,
    required this.title,
    required this.heading,
    required this.row,
    required this.body,
    required this.small,
    required this.caption,
    required this.label,
    required this.number,
    required this.figure,
    required this.pen,
  });

  factory AppType.of(Palette p) {
    TextStyle head(double size, double height, FontWeight weight, [Color? c]) =>
        TextStyle(
          fontFamily: headFont,
          fontFamilyFallback: const [bodyFont],
          fontSize: size,
          height: height,
          fontWeight: weight,
          color: c ?? p.ink,
          letterSpacing: size > 24 ? -size * .012 : 0,
          leadingDistribution: TextLeadingDistribution.even,
        );
    TextStyle text(double size, double height, FontWeight weight, Color c) =>
        TextStyle(
          fontFamily: bodyFont,
          fontSize: size,
          height: height,
          fontWeight: weight,
          color: c,
          // Material adds its own spacing unless told not to.
          letterSpacing: 0,
          leadingDistribution: TextLeadingDistribution.even,
        );
    const tabular = [FontFeature.tabularFigures()];
    return AppType(
      hero: head(46, 1, FontWeight.w800),
      display: head(32, 1.1, FontWeight.w800),
      title: head(22, 1.2, FontWeight.w700),
      heading: head(18, 1.25, FontWeight.w700),
      row: text(16.5, 1.3, FontWeight.w600, p.ink),
      body: text(16, 1.5, FontWeight.w400, p.ink),
      small: text(14.5, 1.4, FontWeight.w400, p.inkSoft),
      caption: text(13, 1.35, FontWeight.w500, p.inkFaint),
      label: text(16, 1.2, FontWeight.w600, p.ink),
      number: head(18, 1.2, FontWeight.w700).copyWith(fontFeatures: tabular),
      figure: head(42, 1, FontWeight.w800).copyWith(fontFeatures: tabular),
      pen: TextStyle(
        fontFamily: penFont,
        fontSize: 22,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: p.pen,
      ),
    );
  }

  static const headFont = 'Gabarito';
  static const bodyFont = 'AtkinsonNext';
  static const penFont = 'RedPen';

  /// One or two words on a splash or a celebration.
  final TextStyle hero;

  /// Page titles.
  final TextStyle display;

  /// Section headings.
  final TextStyle title;

  /// Headings inside a panel or sheet.
  final TextStyle heading;

  /// The name of a thing in a list.
  final TextStyle row;

  final TextStyle body;

  /// Supporting text under a heading or row.
  final TextStyle small;

  /// Dates, counts and other details people glance at.
  final TextStyle caption;

  /// Buttons, tabs and form labels.
  final TextStyle label;

  /// Numbers in lists and tables. Digits line up.
  final TextStyle number;

  /// One big number.
  final TextStyle figure;

  /// The teacher's handwriting.
  final TextStyle pen;

  TextTheme get material => TextTheme(
    displaySmall: display,
    headlineMedium: display,
    headlineSmall: title,
    titleLarge: title,
    titleMedium: heading,
    titleSmall: row,
    bodyLarge: body,
    bodyMedium: body,
    bodySmall: small,
    labelLarge: label,
    labelMedium: caption,
    labelSmall: caption,
  );

  @override
  AppType copyWith() => this;

  @override
  AppType lerp(AppType? other, double t) {
    if (other == null) return this;
    TextStyle mix(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return AppType(
      hero: mix(hero, other.hero),
      display: mix(display, other.display),
      title: mix(title, other.title),
      heading: mix(heading, other.heading),
      row: mix(row, other.row),
      body: mix(body, other.body),
      small: mix(small, other.small),
      caption: mix(caption, other.caption),
      label: mix(label, other.label),
      number: mix(number, other.number),
      figure: mix(figure, other.figure),
      pen: mix(pen, other.pen),
    );
  }
}
