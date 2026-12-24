import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// A loan as a path from the day it was borrowed to the day it is due, with the
/// sun where today is. Late loans run on past the due date in red.
class LoanPath extends StatelessWidget {
  const LoanPath(this.loan, {super.key});

  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    final whole = math.max(1, daysBetween(loan.issuedOn, loan.dueOn));
    final gone = math.max(0, daysBetween(loan.issuedOn, fmt.now));
    final late = gone > whole;
    final length = math.max(whole, gone);
    final caption = context.type.caption;
    return Semantics(
      label:
          'Borrowed ${fmt.shortDate(loan.issuedOn)}, '
          'due ${fmt.shortDate(loan.dueOn)}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: gone / length),
            duration: context.motion(Motion.scene),
            curve: Motion.enter,
            builder: (context, t, _) => CustomPaint(
              size: const Size(double.infinity, 26),
              painter: _LoanPainter(
                at: t,
                due: whole / length,
                line: p.line,
                walked: late ? p.inkFaint : p.accent,
                late: p.bad,
                sun: p.sun,
                ground: p.canvas,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Borrowed ${fmt.shortDate(loan.issuedOn)}',
                  style: caption,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                late
                    ? 'Was due ${fmt.shortDate(loan.dueOn)}'
                    : 'Due ${fmt.shortDate(loan.dueOn)}',
                style: caption.copyWith(color: late ? p.badText : null),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoanPainter extends CustomPainter {
  const _LoanPainter({
    required this.at,
    required this.due,
    required this.line,
    required this.walked,
    required this.late,
    required this.sun,
    required this.ground,
  });

  /// Where today is, and where the due date is, from 0 to 1.
  final double at;
  final double due;
  final Color line;
  final Color walked;
  final Color late;
  final Color sun;
  final Color ground;

  static const _r = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    double x(double t) => _r + (size.width - _r * 2) * t;
    final stroke = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset(x(0), y), Offset(x(1), y), stroke..color = line)
      ..drawLine(
        Offset(x(0), y),
        Offset(x(math.min(at, due)), y),
        stroke..color = walked,
      );
    if (at > due) {
      canvas.drawLine(
        Offset(x(due), y),
        Offset(x(at), y),
        stroke..color = late,
      );
    }
    // The due date is a post beside the path.
    canvas
      ..drawLine(
        Offset(x(due), y - 9),
        Offset(x(due), y + 9),
        stroke
          ..strokeWidth = 3
          ..color = at > due ? late : walked,
      )
      ..drawCircle(Offset(x(at), y), _r + 2.5, Paint()..color = ground)
      ..drawCircle(Offset(x(at), y), _r, Paint()..color = sun);
  }

  @override
  bool shouldRepaint(_LoanPainter old) =>
      old.at != at || old.due != due || old.walked != walked;
}
