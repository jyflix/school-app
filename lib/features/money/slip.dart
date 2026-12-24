import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Colours and type for things printed on paper: dark ink on a light sheet, in
/// dark mode too.
class PaperInk extends StatelessWidget {
  const PaperInk({super.key, required this.builder});

  /// Builds what is printed. [sheet] is the colour of the paper itself, dimmed a
  /// little at night so it does not glare.
  final Widget Function(BuildContext context, Color sheet) builder;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context.read<SessionStore>().role, Brightness.light);
    final sheet = context.colors.isDark
        ? const Color(0xFFE2DBC8)
        : const Color(0xFFF9F2DF);
    return Theme(
      data: Theme.of(context).copyWith(extensions: [p, AppType.of(p)]),
      child: Builder(builder: (context) => builder(context, sheet)),
    );
  }
}

/// A strip of paper with a zigzag edge where it was torn off.
class TornPaper extends StatelessWidget {
  const TornPaper({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.fromLTRB(18, 18, 18, 24),
    this.radius = 14,
  });

  final Widget child;

  /// Defaults to the panel colour.
  final Color? color;
  final EdgeInsets padding;

  /// Rounding of the two corners that were not torn.
  final double radius;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _ZigzagClip(radius),
    child: ColoredBox(
      color: color ?? context.colors.surface,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class _ZigzagClip extends CustomClipper<Path> {
  const _ZigzagClip(this.radius);

  final double radius;

  static const _depth = 7.0;

  @override
  Path getClip(Size size) {
    final teeth = (size.width / 13).round().clamp(4, 200);
    final step = size.width / teeth;
    final path = Path()
      ..moveTo(0, radius)
      ..quadraticBezierTo(0, 0, radius, 0)
      ..lineTo(size.width - radius, 0)
      ..quadraticBezierTo(size.width, 0, size.width, radius)
      ..lineTo(size.width, size.height - _depth);
    for (var i = teeth - 1; i >= 0; i--) {
      path
        ..lineTo((i + .5) * step, size.height)
        ..lineTo(i * step, size.height - _depth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_ZigzagClip old) => old.radius != radius;
}

/// The dashed line between parts of a receipt.
class DashedRule extends StatelessWidget {
  const DashedRule({super.key, this.gap = 12});

  /// Space above and below.
  final double gap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: gap),
    child: CustomPaint(
      size: const Size(double.infinity, 1.5),
      painter: _DashPainter(context.colors.ink.withValues(alpha: .28)),
    ),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.round;
    final n = (size.width / 9).floor();
    final step = size.width / n;
    for (var i = 0; i < n; i++) {
      final x = (i + .5) * step;
      canvas.drawLine(
        Offset(x - 1.8, size.height / 2),
        Offset(x + 1.8, size.height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// A line on a bill or receipt: what it is on the left, how much on the right.
class SlipLine extends StatelessWidget {
  const SlipLine(this.label, this.value, {super.key, this.strong = false});

  final String label;
  final String value;

  /// For totals.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: strong
                    ? type.row
                    : type.small.copyWith(color: context.colors.ink),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              value,
              textAlign: TextAlign.end,
              style: strong
                  ? type.number
                  : type.number.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
