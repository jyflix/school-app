import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// The wood and paper every shelf in the library is made of.
@immutable
class Wood {
  const Wood._(this.face, this.shade, this.paper, this.ink);

  factory Wood.of(BuildContext context) => context.colors.isDark
      ? const Wood._(
          Color(0xFF80593A),
          Color(0xFF5F4028),
          Color(0xFFDDD0B4),
          Color(0xFF2E2114),
        )
      : const Wood._(
          Color(0xFFCB9763),
          Color(0xFFA9754B),
          Color(0xFFF6ECD6),
          Color(0xFF3A2A1A),
        );

  final Color face;
  final Color shade;

  /// The paper tabs tacked to the front of a shelf, and the writing on them.
  final Color paper;
  final Color ink;

  /// How thick a shelf is.
  static const board = 24.0;
}

/// The front edge of a shelf.
class Board extends StatelessWidget {
  const Board({super.key, this.height = Wood.board, this.child});

  final double height;

  /// Tabs tacked to the front.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final wood = Wood.of(context);
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: wood.face,
          border: Border(bottom: BorderSide(color: wood.shade, width: 5)),
        ),
        child: child,
      ),
    );
  }
}

/// A small paper tab with a shelf mark or a count, tacked to a [Board].
class ShelfTab extends StatelessWidget {
  const ShelfTab(this.text, {super.key, this.color, this.ink});

  final String text;

  /// Default to plain paper and dark ink.
  final Color? color;
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final wood = Wood.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? wood.paper,
        borderRadius: BorderRadius.circular(2.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        child: Text(
          text,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: context.type.number.copyWith(
            fontSize: 12.5,
            height: 1.15,
            color: ink ?? wood.ink,
          ),
        ),
      ),
    );
  }
}

/// A bookend cut like the fin of a sundial, for the end of the last row.
class Bookend extends StatelessWidget {
  const Bookend({super.key});

  static const size = Size(34, 66);

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: size,
    painter: _BookendPainter(context.colors.hill, context.colors.hillShade),
  );
}

class _BookendPainter extends CustomPainter {
  const _BookendPainter(this.color, this.shade);

  final Color color;
  final Color shade;

  @override
  void paint(Canvas canvas, Size size) {
    final fin = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height - 6)
      ..lineTo(0, size.height - 6)
      ..close();
    canvas
      ..drawPath(fin, Paint()..color = color)
      ..drawRect(
        Rect.fromLTRB(0, size.height - 6, size.width, size.height),
        Paint()..color = shade,
      );
  }

  @override
  bool shouldRepaint(_BookendPainter old) => old.color != color;
}
