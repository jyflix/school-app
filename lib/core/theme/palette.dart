import 'package:material_ui/material_ui.dart';

import '../../data/models/people.dart';

/// Every colour the app uses, for one role in one brightness.
///
/// Read it with `context.colors`. Three rules keep screens calm:
/// * [accent] is the role's own colour and marks what can be acted on.
/// * [sun] only ever means "happening now".
/// * [good], [warn] and [bad] carry status and always come with an icon or word.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.raised,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.hill,
    required this.hillShade,
    required this.wash,
    required this.sun,
    required this.onSun,
    required this.good,
    required this.warn,
    required this.bad,
    required this.goodText,
    required this.warnText,
    required this.badText,
    required this.series,
    required this.grid,
    required this.pen,
  });

  factory Palette.of(Role role, Brightness brightness) {
    final accent = roleAccent(role, brightness);
    return brightness == Brightness.light
        ? _light(accent)
        : _dark(accent, roleAccent(role, Brightness.light));
  }

  static const _night = Color(0xFF0B0D14);

  static Palette _light(Color accent) {
    const white = Color(0xFFFFFFFF);
    const ink = Color(0xFF14171F);
    return Palette(
      brightness: Brightness.light,
      canvas: white,
      surface: Color.lerp(white, accent, .05)!,
      raised: white,
      ink: ink,
      inkSoft: const Color(0xFF474D5E),
      inkFaint: const Color(0xFF666C7E),
      line: ink.withValues(alpha: .1),
      accent: accent,
      onAccent: white,
      hill: accent,
      hillShade: Color.lerp(accent, _night, .2)!,
      wash: Color.lerp(white, accent, .11)!,
      sun: const Color(0xFFFFC93C),
      onSun: ink,
      good: const Color(0xFF0AAC23),
      warn: const Color(0xFFFBB315),
      bad: const Color(0xFFDC3C3D),
      goodText: const Color(0xFF006C10),
      warnText: const Color(0xFF7A5200),
      badText: const Color(0xFFB3261E),
      series: const [
        Color(0xFF257DE0),
        Color(0xFFF47230),
        Color(0xFF00B894),
        Color(0xFFF2A600),
        Color(0xFFEE7FAC),
        Color(0xFF008A17),
        Color(0xFF6A4CE2),
        Color(0xFFEC4647),
      ],
      grid: ink.withValues(alpha: .08),
      pen: const Color(0xFFD3202B),
    );
  }

  static Palette _dark(Color accent, Color dayAccent) {
    const ink = Color(0xFFF3F4F8);
    return Palette(
      brightness: Brightness.dark,
      canvas: Color.lerp(const Color(0xFF0D0F14), accent, .025)!,
      surface: Color.lerp(const Color(0xFF16191F), accent, .055)!,
      raised: Color.lerp(const Color(0xFF1C2028), accent, .055)!,
      ink: ink,
      inkSoft: const Color(0xFFBFC4D2),
      inkFaint: const Color(0xFF9AA0B2),
      line: ink.withValues(alpha: .12),
      accent: accent,
      onAccent: const Color(0xFF10131A),
      hill: Color.lerp(dayAccent, _night, .34)!,
      hillShade: Color.lerp(dayAccent, _night, .52)!,
      wash: Color.lerp(const Color(0xFF16191F), accent, .17)!,
      sun: const Color(0xFFFFD25E),
      onSun: const Color(0xFF14171F),
      good: const Color(0xFF0AAC23),
      warn: const Color(0xFFFBB315),
      bad: const Color(0xFFEB6263),
      goodText: const Color(0xFF63CF65),
      warnText: const Color(0xFFFFCB5C),
      badText: const Color(0xFFFF9C97),
      series: const [
        Color(0xFF338CED),
        Color(0xFFE76624),
        Color(0xFF00A888),
        Color(0xFFD28E05),
        Color(0xFFE24D8B),
        Color(0xFF0AAC23),
        Color(0xFF9887EF),
        Color(0xFFEB6263),
      ],
      grid: ink.withValues(alpha: .1),
      pen: const Color(0xFFFF6B6B),
    );
  }

  final Brightness brightness;

  /// The page itself.
  final Color canvas;

  /// A panel sitting on the page.
  final Color surface;

  /// Sheets, menus and anything else that floats.
  final Color raised;

  /// Text, from most to least important. All three pass AA on every surface.
  final Color ink;
  final Color inkSoft;
  final Color inkFaint;

  /// Hairlines between rows.
  final Color line;

  final Color accent;
  final Color onAccent;

  /// The role-coloured ground under the sky, and shadows cast on it. Text on
  /// either is always white, in light and dark mode.
  final Color hill;
  final Color hillShade;

  /// Accent-tinted fill for selected rows and quiet buttons.
  final Color wash;

  /// Reserved for whatever is happening right now.
  final Color sun;
  final Color onSun;

  /// Status fills, for icons and dots.
  final Color good;
  final Color warn;
  final Color bad;

  /// Status colours dark or light enough to read as text.
  final Color goodText;
  final Color warnText;
  final Color badText;

  /// Chart series in fixed order. Never used for text.
  final List<Color> series;
  final Color grid;

  /// The teacher's red pen.
  final Color pen;

  bool get isDark => brightness == Brightness.dark;

  /// [color] mixed into the page, for quiet fills behind icons and tags.
  Color tint(Color color, [double amount = .14]) => Color.lerp(
    isDark ? surface : canvas,
    color,
    isDark ? amount + .06 : amount,
  )!;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      brightness: t < .5 ? brightness : other.brightness,
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      ink: mix(ink, other.ink),
      inkSoft: mix(inkSoft, other.inkSoft),
      inkFaint: mix(inkFaint, other.inkFaint),
      line: mix(line, other.line),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      hill: mix(hill, other.hill),
      hillShade: mix(hillShade, other.hillShade),
      wash: mix(wash, other.wash),
      sun: mix(sun, other.sun),
      onSun: mix(onSun, other.onSun),
      good: mix(good, other.good),
      warn: mix(warn, other.warn),
      bad: mix(bad, other.bad),
      goodText: mix(goodText, other.goodText),
      warnText: mix(warnText, other.warnText),
      badText: mix(badText, other.badText),
      series: t < .5 ? series : other.series,
      grid: mix(grid, other.grid),
      pen: mix(pen, other.pen),
    );
  }
}

/// The colour that belongs to a role.
Color roleAccent(Role role, Brightness brightness) {
  final light = brightness == Brightness.light;
  return switch (role) {
    Role.student => light ? const Color(0xFF1F5FE0) : const Color(0xFF8AB4FF),
    Role.parent => light ? const Color(0xFFC4432E) : const Color(0xFFFF9C87),
    Role.teacher => light ? const Color(0xFF0A7B57) : const Color(0xFF5FD6A8),
    Role.admin => light ? const Color(0xFF5A3FC0) : const Color(0xFFB9A5FF),
    Role.accountant =>
      light ? const Color(0xFF00707E) : const Color(0xFF5FD0DC),
    Role.librarian => light ? const Color(0xFF9C2C63) : const Color(0xFFF48BBE),
    Role.driver => light ? const Color(0xFF9A5B00) : const Color(0xFFFFC14D),
    Role.frontDesk => light ? const Color(0xFF3F5873) : const Color(0xFFA9C1DB),
  };
}
