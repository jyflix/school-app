import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// What school paper looks like. It has its own colours, by day and by night,
/// because it stays paper whoever is holding it.
@immutable
class PaperLook {
  const PaperLook({
    required this.face,
    required this.back,
    required this.shade,
    required this.deep,
    required this.edge,
    required this.shadow,
    required this.rule,
    required this.margin,
    required this.ink,
    required this.faint,
  });

  factory PaperLook.of(BuildContext context) {
    final p = context.colors;
    return p.isDark
        ? PaperLook(
            face: const Color(0xFF26241F),
            back: const Color(0xFF6A6350),
            shade: const Color(0xFF565040),
            deep: const Color(0xFF443F32),
            edge: const Color(0xFF4F4A3C),
            shadow: const Color(0xFF0B0A07),
            rule: const Color(0xFF39404C),
            margin: const Color(0xFF74433F),
            ink: p.ink,
            faint: p.inkFaint,
          )
        : PaperLook(
            face: const Color(0xFFFFFAEF),
            back: const Color(0xFFF5ECD8),
            shade: const Color(0xFFE9DDC2),
            deep: const Color(0xFFD6C6A5),
            edge: const Color(0xFFD9CDB2),
            shadow: const Color(0xFF5E4A22),
            rule: const Color(0xFFCFDDEA),
            margin: const Color(0xFFF0B5AE),
            ink: p.ink,
            faint: p.inkFaint,
          );
  }

  /// Paper with nothing to read on it. At night it can be lighter than a page
  /// that carries writing, so that it stands out.
  factory PaperLook.plain(BuildContext context) {
    final look = PaperLook.of(context);
    if (!context.colors.isDark) return look;
    Color lift(Color c) => Color.lerp(c, const Color(0xFFF5ECD8), .45)!;
    return PaperLook(
      face: lift(look.face),
      back: lift(look.back),
      shade: lift(look.shade),
      deep: lift(look.deep),
      edge: lift(look.edge),
      shadow: look.shadow,
      rule: look.rule,
      margin: look.margin,
      ink: look.ink,
      faint: look.faint,
    );
  }

  /// The ruled side.
  final Color face;

  /// The plain side, and two steps of it turned from the light.
  final Color back;
  final Color shade;
  final Color deep;

  /// Where the paper is cut or folded.
  final Color edge;

  /// Laid thinly over a piece that is turning away from the light.
  final Color shadow;

  /// The ruled lines and the line down the margin.
  final Color rule;
  final Color margin;

  /// The student's writing, and the hint before there is any.
  final Color ink;
  final Color faint;

  @override
  bool operator ==(Object other) =>
      other is PaperLook && other.face == face && other.ink == ink;

  @override
  int get hashCode => Object.hash(face, ink);
}
