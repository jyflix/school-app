import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// The board at the school gate, with the name and motto on it. It swings when
/// a new name goes up.
class SchoolSign extends StatelessWidget {
  const SchoolSign({
    super.key,
    required this.name,
    required this.motto,
    required this.nudge,
    required this.onTap,
  });

  final String name;
  final String motto;

  /// Swings the board each time it changes.
  final int nudge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    Widget chain() => Container(width: 3, height: 15, color: p.inkFaint);
    return Pressable(
      onTap: onTap,
      radius: Corners.panel,
      label: '$name. $motto. Change the name or motto',
      excludeChildSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Corners.panel),
        child: CustomPaint(
          painter: _GatePainter(p),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(42, 34, 42, 54),
            child: Swing(
              angle: .045,
              nudge: nudge,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 34),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [chain(), chain()],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                    decoration: BoxDecoration(
                      color: p.hill,
                      borderRadius: BorderRadius.circular(Corners.control),
                      border: Border.all(color: p.hillShade, width: 4),
                    ),
                    child: Column(
                      children: [
                        _Name(name),
                        if (motto.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Text(
                            motto,
                            textAlign: TextAlign.center,
                            style: type.small.copyWith(color: Colors.white),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The name of the school, small enough for its longest word to stay whole.
class _Name extends StatelessWidget {
  const _Name(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final style = context.type.display.copyWith(
        color: Colors.white,
        fontSize: 27,
      );
      final painter = TextPainter(
        text: TextSpan(text: name, style: asShown(context, style)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final fit = (box.maxWidth - 1) / math.max(1, painter.minIntrinsicWidth);
      painter.dispose();
      return Text(
        name.isEmpty ? ' ' : name,
        textAlign: TextAlign.center,
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        // A made-up word as long as the sign is still cut, not shrunk away.
        style: style.copyWith(fontSize: 27 * fit.clamp(.45, 1)),
      );
    },
  );
}

/// Two posts and a bar for the board to hang from, with the grounds behind.
class _GatePainter extends CustomPainter {
  const _GatePainter(this.colors);

  final Palette colors;

  static const _bar = 28.0;

  @override
  void paint(Canvas canvas, Size size) {
    final p = colors;
    final w = size.width, h = size.height;
    final fill = Paint();
    canvas
      ..drawRect(Offset.zero & size, fill..color = p.surface)
      ..drawPath(
        Path()
          ..moveTo(0, h * .62)
          ..quadraticBezierTo(w * .26, h * .3, w * .56, h * .66)
          ..quadraticBezierTo(w * .8, h * .4, w, h * .58)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        fill..color = p.wash,
      )
      ..drawPath(
        Path()
          ..moveTo(0, h - 46)
          ..quadraticBezierTo(w * .5, h - 66, w, h - 42)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        fill..color = Color.lerp(p.wash, p.accent, p.isDark ? .1 : .12)!,
      );

    // Wood keeps its own colour, a little deeper at night.
    fill.color = p.isDark ? const Color(0xFF7B583D) : const Color(0xFF9A6F4C);
    RRect plank(Rect r) => RRect.fromRectAndRadius(r, const Radius.circular(3));
    canvas
      ..drawRRect(plank(Rect.fromLTRB(22, _bar - 14, 31, h - 26)), fill)
      ..drawRRect(plank(Rect.fromLTRB(w - 31, _bar - 14, w - 22, h - 26)), fill)
      ..drawRRect(plank(Rect.fromLTRB(12, _bar, w - 12, _bar + 9)), fill);
  }

  @override
  bool shouldRepaint(_GatePainter old) => old.colors != colors;
}
