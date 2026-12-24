import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// How an option looks before and after the question is answered.
enum OptionLook {
  /// Still to choose from.
  open,

  /// Chosen, and right.
  right,

  /// Chosen, and wrong.
  wrong,

  /// Right, but not chosen.
  missed,

  /// Neither chosen nor right.
  other,
}

/// One answer to choose. It locks as soon as anything is chosen.
class QuizOption extends StatelessWidget {
  const QuizOption({
    super.key,
    required this.letter,
    required this.text,
    required this.look,
    required this.onTap,
  });

  final String letter;
  final String text;
  final OptionLook look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final (edge, fill, ink) = switch (look) {
      OptionLook.open ||
      OptionLook.other => (Colors.transparent, p.surface, p.ink),
      OptionLook.right ||
      OptionLook.missed => (p.goodText, p.tint(p.good), p.ink),
      OptionLook.wrong => (p.badText, p.tint(p.bad), p.ink),
    };
    return Semantics(
      label: switch (look) {
        OptionLook.right => 'Your answer, right',
        OptionLook.wrong => 'Your answer, wrong',
        OptionLook.missed => 'The right answer',
        _ => null,
      },
      child: Shake(
        trigger: look == OptionLook.wrong ? 1 : 0,
        child: AnimatedOpacity(
          duration: context.motion(Motion.base),
          opacity: look == OptionLook.other ? .5 : 1,
          child: Pressable(
            onTap: onTap,
            haptic: false,
            child: AnimatedContainer(
              duration: context.motion(Motion.base),
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(Corners.tile),
                border: Border.all(color: edge, width: 2),
              ),
              child: Row(
                children: [
                  _Badge(letter, look),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Text(
                      text,
                      style: context.type.row.copyWith(color: ink),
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

/// The option's letter, which becomes a tick or a cross.
class _Badge extends StatelessWidget {
  const _Badge(this.letter, this.look);

  final String letter;
  final OptionLook look;

  static const _size = 34.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fill = switch (look) {
      OptionLook.right || OptionLook.missed => p.goodText,
      OptionLook.wrong => p.badText,
      _ => p.canvas,
    };
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (look == OptionLook.right) const Positioned.fill(child: Burst()),
        AnimatedContainer(
          duration: context.motion(Motion.quick),
          width: _size,
          height: _size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          child: switch (look) {
            OptionLook.right || OptionLook.missed => DrawnTick(
              size: 26,
              color: p.canvas,
              width: 3.6,
            ),
            OptionLook.wrong => Icon(
              Symbols.close_rounded,
              size: 24,
              weight: 700,
              color: p.canvas,
            ),
            _ => Text(
              letter,
              textScaler: TextScaler.noScaling,
              style: context.type.number.copyWith(
                fontSize: 16,
                height: 1.1,
                color: p.inkSoft,
              ),
            ),
          },
        ),
      ],
    );
  }
}

/// A small ring of rays that flies out once, the moment it appears.
class Burst extends StatelessWidget {
  const Burst({super.key, this.color, this.reach = 1.5});

  /// Defaults to the colour for good news.
  final Color? color;

  /// How far the rays get, as a share of the box.
  final double reach;

  @override
  Widget build(BuildContext context) {
    if (context.calm) return const SizedBox.shrink();
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 640),
        builder: (context, t, _) => CustomPaint(
          painter: _BurstPainter(t, color ?? context.colors.good, reach),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter(this.t, this.color, this.reach);

  final double t;
  final Color color;
  final double reach;

  static const _rays = 12;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0 || t == 1) return;
    final s = size.shortestSide;
    final centre = size.center(Offset.zero);
    // The far end leads and the near end catches up, so each ray shrinks away.
    final head = Curves.easeOutCubic.transform(t);
    final tail = Curves.easeInOutCubic.transform(t);
    final pen = Paint()
      ..color = color.withValues(alpha: 1 - Curves.easeInQuart.transform(t))
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < _rays; i++) {
      final long = i.isEven;
      final angle = i * math.pi * 2 / _rays - math.pi / 2;
      final way = Offset(math.cos(angle), math.sin(angle));
      final far = s * (.5 + (reach - .5) * head * (long ? 1 : .74));
      final near = s * (.5 + (reach - .5) * tail * (long ? 1 : .74));
      canvas.drawLine(
        centre + way * near,
        centre + way * far,
        pen..strokeWidth = s * (long ? .1 : .075),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t || old.color != color;
}
