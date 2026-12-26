import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/on_time.dart';
import '../../core/core.dart';

/// One classroom, as seen from outside.
typedef ClassWindow = ({String id, String label, int size, int? there});

/// The school from the front, with a window for every class. A window lights up
/// once that class has taken its register, and shows how many are inside. The
/// clock on the tower tells the school's time.
class SchoolBuilding extends StatelessWidget {
  const SchoolBuilding({super.key, required this.windows, required this.onTap});

  final List<ClassWindow> windows;
  final ValueChanged<String> onTap;

  static const _across = 4;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final rows = (windows.length / _across).ceil();
    final text = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35);
    final tall = 34 + text.scale(28);
    return LayoutBuilder(
      builder: (context, box) {
        final inset = box.maxWidth * .075;
        return SizedBox(
          height: 96 + rows * (tall + 12) + 26,
          child: CustomPaint(
            painter: _Facade(
              sky: p.wash,
              wall: p.hill,
              trim: p.hillShade,
              ground: Color.lerp(p.hill, p.wash, p.isDark ? .6 : .72)!,
              dark: p.isDark,
              minute: watchMinute(context).minuteOfDay,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(inset + 10, 92, inset + 10, 24),
              child: Column(
                children: [
                  for (var r = 0; r < rows; r++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        spacing: 9,
                        children: [
                          for (var c = 0; c < _across; c++)
                            Expanded(
                              child: r * _across + c < windows.length
                                  ? SizedBox(
                                      height: tall,
                                      child: _Window(
                                        windows[r * _across + c],
                                        order: r * _across + c,
                                        text: text,
                                        onTap: onTap,
                                      ),
                                    )
                                  : const SizedBox(),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Window extends StatelessWidget {
  const _Window(
    this.window, {
    required this.order,
    required this.text,
    required this.onTap,
  });

  final ClassWindow window;
  final int order;
  final TextScaler text;
  final ValueChanged<String> onTap;

  static const _unlit = Color(0xFF1B2547);
  static const _lit = Color(0xFFFFE9B8);
  static const _ink = Color(0xFF2B2410);

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final (:id, :label, :size, :there) = window;
    final lit = there != null;
    return Pressable(
      onTap: () => onTap(id),
      radius: 9,
      dip: .94,
      excludeChildSemantics: true,
      label: lit
          ? '$label, $there of $size in school'
          : '$label, register not taken',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: lit ? 1 : 0),
        duration: context.motion(
          Motion.slow + Motion.stagger * 2 * (order + 2),
        ),
        curve: Interval(
          (order + 2) * 90 / (420 + 90 * (order + 2)),
          1,
          curve: Curves.easeOut,
        ),
        builder: (context, on, _) {
          final ink = Color.lerp(Colors.white, _ink, on)!;
          return DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(_unlit, _lit, on),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: Colors.white.withValues(alpha: .9),
                width: 2.5,
              ),
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      id,
                      textScaler: text,
                      style: type.heading.copyWith(color: ink, height: 1.1),
                    ),
                    if (lit)
                      Text(
                        there == size ? 'All in' : '$there of $size',
                        textScaler: text,
                        style: type.caption.copyWith(
                          color: ink,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else
                      Icon(
                        Symbols.pending_rounded,
                        size: text.scale(17),
                        fill: 1,
                        color: ink,
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Walls, roof, clock tower and the hill behind.
class _Facade extends CustomPainter {
  const _Facade({
    required this.sky,
    required this.wall,
    required this.trim,
    required this.ground,
    required this.dark,
    required this.minute,
  });

  final Color sky;
  final Color wall;
  final Color trim;
  final Color ground;
  final bool dark;

  /// What the clock on the tower says, in minutes from midnight.
  final int minute;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cx = w / 2;
    Paint fill(Color c) => Paint()..color = c;
    canvas
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(Corners.panel),
        ),
      )
      ..drawRect(Offset.zero & size, fill(sky))
      ..drawOval(
        Rect.fromCenter(
          center: Offset(w * .16, h * .82),
          width: w * .9,
          height: h * .9,
        ),
        fill(ground),
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(w * .92, h * .86),
          width: w * .8,
          height: h * .8,
        ),
        fill(ground),
      );

    final left = w * .075, right = w - left;
    const roof = 78.0, eaves = 60.0;
    // The clock tower stands behind the roof.
    final tower = Rect.fromLTRB(cx - 27, 34, cx + 27, roof);
    canvas
      ..drawRect(tower, fill(wall))
      ..drawPath(
        Path()
          ..moveTo(cx - 34, 35)
          ..lineTo(cx, 9)
          ..lineTo(cx + 34, 35)
          ..close(),
        fill(trim),
      )
      ..drawCircle(Offset(cx, 47), 9.5, fill(Colors.white));
    final hand = Paint()
      ..color = const Color(0xFF14171F)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    Offset at(double turns, double length) =>
        Offset(cx, 47) +
        Offset.fromDirection((turns - .25) * math.pi * 2, length);
    canvas
      ..drawLine(Offset(cx, 47), at(minute % 60 / 60, 6.6), hand)
      ..drawLine(Offset(cx, 47), at(minute % 720 / 720, 4.3), hand)
      ..drawPath(
        Path()
          ..moveTo(left - 10, roof + 4)
          ..lineTo(left + 14, eaves)
          ..lineTo(right - 14, eaves)
          ..lineTo(right + 10, roof + 4)
          ..close(),
        fill(trim),
      )
      ..drawRect(Rect.fromLTRB(left, roof + 3, right, h), fill(wall))
      ..drawRect(Rect.fromLTRB(0, h - 14, w, h), fill(trim));
    // A few trees, to say this is outside.
    for (final (x, s) in [(left * .42, 1.0), (w - left * .4, .86)]) {
      canvas
        ..drawRect(
          Rect.fromCenter(center: Offset(x, h - 24), width: 4, height: 26 * s),
          fill(trim),
        )
        ..drawOval(
          Rect.fromCenter(
            center: Offset(x, h - 26 - 24 * s),
            width: math.min(26, left * .8) * s,
            height: 44 * s,
          ),
          fill(dark ? const Color(0xFF1F5B47) : const Color(0xFF3C9C77)),
        );
    }
  }

  @override
  bool shouldRepaint(_Facade old) =>
      old.sky != sky ||
      old.wall != wall ||
      old.dark != dark ||
      old.minute != minute;
}
