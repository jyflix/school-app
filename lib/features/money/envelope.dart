import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A closed pay envelope, seen from the back.
class Envelope extends StatelessWidget {
  const Envelope({super.key, this.width = 54});

  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * .7),
      painter: _ClosedPainter(context.colors.accent, context.colors.isDark),
    ),
  );
}

/// Where an envelope is about to be.
class EnvelopePlace extends StatelessWidget {
  const EnvelopePlace({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PlacePainter(context.colors.ink.withValues(alpha: .3)),
  );
}

class _PlacePainter extends CustomPainter {
  const _PlacePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => _dashedCard(
    canvas,
    RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      Radius.circular(size.width * .1),
    ),
    color,
    dashes: 32,
  );

  @override
  bool shouldRepaint(_PlacePainter old) => old.color != color;
}

void _dashedCard(
  Canvas canvas,
  RRect card,
  Color color, {
  required int dashes,
}) {
  final pen = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round
    ..color = color;
  final edge = (Path()..addRRect(card)).computeMetrics().first;
  final step = edge.length / dashes;
  for (var i = 0; i < dashes; i++) {
    canvas.drawPath(edge.extractPath(i * step, (i + .5) * step), pen);
  }
}

Color _shade(Color color, double amount) => amount < 0
    ? Color.lerp(color, Colors.black, -amount)!
    : Color.lerp(color, Colors.white, amount)!;

class _ClosedPainter extends CustomPainter {
  const _ClosedPainter(this.color, this.dark);

  final Color color;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    final body = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(w * .1),
    );
    canvas
      ..save()
      ..clipRRect(body)
      ..drawRRect(body, Paint()..color = color)
      // The fold that comes up from the bottom.
      ..drawPath(
        Path()
          ..moveTo(0, h)
          ..lineTo(w * .5, h * .46)
          ..lineTo(w, h)
          ..close(),
        Paint()..color = _shade(color, -.12),
      )
      // The flap.
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(w * .43, h * .56)
          ..quadraticBezierTo(w * .5, h * .65, w * .57, h * .56)
          ..lineTo(w, 0)
          ..close(),
        Paint()..color = _shade(color, dark ? .34 : .24),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ClosedPainter old) =>
      old.color != color || old.dark != dark;
}

/// An open envelope with a slip of paper standing in it. The slip rises out of
/// the envelope when it first appears.
class EnvelopeWithSlip extends StatefulWidget {
  const EnvelopeWithSlip({super.key, required this.slip});

  /// The paper. Its last [hidden] points are inside the envelope.
  final Widget slip;

  /// How much of the slip the envelope covers.
  static const hidden = 58.0;

  @override
  State<EnvelopeWithSlip> createState() => _EnvelopeWithSlipState();
}

class _EnvelopeWithSlipState extends State<EnvelopeWithSlip>
    with SingleTickerProviderStateMixin {
  static const _pocket = 104.0;

  late final _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    context.calm ? _rise.value = 1 : _rise.forward();
  }

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.colors.accent;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _pocket,
          child: CustomPaint(painter: _OpenPainter(color, front: false)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            18,
            0,
            18,
            _pocket - EnvelopeWithSlip.hidden,
          ),
          child: ClipRect(
            clipper: const _BelowOnly(),
            child: AnimatedBuilder(
              animation: _rise,
              child: widget.slip,
              builder: (context, slip) => FractionalTranslation(
                translation: Offset(
                  0,
                  .82 * (1 - Motion.enter.transform(_rise.value)),
                ),
                child: slip,
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _pocket,
          child: IgnorePointer(
            child: CustomPaint(painter: _OpenPainter(color, front: true)),
          ),
        ),
      ],
    );
  }
}

/// Hides whatever hangs out below, and lets the rest be.
class _BelowOnly extends CustomClipper<Rect> {
  const _BelowOnly();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-40, -40, size.width + 40, size.height);

  @override
  bool shouldReclip(_BelowOnly old) => false;
}

class _OpenPainter extends CustomPainter {
  const _OpenPainter(this.color, {required this.front});

  final Color color;

  /// The pocket in front of the paper, or the lining behind it.
  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    final body = RRect.fromRectAndCorners(
      Offset.zero & size,
      bottomLeft: const Radius.circular(20),
      bottomRight: const Radius.circular(20),
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(6),
    );
    if (!front) {
      canvas.drawRRect(body, Paint()..color = _shade(color, -.42));
      return;
    }
    canvas
      ..save()
      ..clipRRect(body)
      ..drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(w * .5, h * .62)
          ..lineTo(w, 0)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = color,
      )
      ..drawPath(
        Path()
          ..moveTo(0, h)
          ..lineTo(w * .46, h * .44)
          ..quadraticBezierTo(w * .5, h * .39, w * .54, h * .44)
          ..lineTo(w, h)
          ..close(),
        Paint()..color = _shade(color, .13),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_OpenPainter old) =>
      old.color != color || old.front != front;
}

/// A tiny payslip with a tick on it, or the dashed outline of one that is still
/// to come.
class SlipMark extends StatelessWidget {
  const SlipMark({super.key, required this.paid});

  final bool paid;

  static const size = Size(26, 32);

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      label: paid ? 'Paid' : 'Not paid yet',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: paid ? 1 : 0),
        duration: context.motion(const Duration(milliseconds: 300)),
        builder: (context, t, _) => CustomPaint(
          size: size,
          painter: _SlipMarkPainter(
            t: t,
            empty: p.ink.withValues(alpha: .3),
            paper: p.tint(p.good, p.isDark ? .3 : .18),
            ink: p.goodText,
          ),
        ),
      ),
    );
  }
}

class _SlipMarkPainter extends CustomPainter {
  const _SlipMarkPainter({
    required this.t,
    required this.empty,
    required this.paper,
    required this.ink,
  });

  /// 0 is an empty place, 1 a payslip with its tick drawn.
  final double t;
  final Color empty;
  final Color paper;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final card = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(6),
    );
    if (t < 1) {
      _dashedCard(
        canvas,
        card,
        empty.withValues(alpha: empty.a * (1 - t)),
        dashes: 14,
      );
    }
    if (t == 0) return;
    final grown = Motion.pop.transform((t * 1.6).clamp(0, 1));
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(grown)
      ..translate(-size.width / 2, -size.height / 2)
      ..drawRRect(card, Paint()..color = paper);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    final Size(width: w, height: h) = size;
    final tick =
        (Path()
              ..moveTo(w * .26, h * .52)
              ..lineTo(w * .43, h * .66)
              ..lineTo(w * .74, h * .36))
            .computeMetrics()
            .first;
    canvas
      ..drawPath(
        tick.extractPath(0, tick.length * ((t - .3) / .7).clamp(0, 1)),
        pen,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_SlipMarkPainter old) =>
      old.t != t || old.paper != paper || old.ink != ink || old.empty != empty;
}
