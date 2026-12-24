import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import '../theme/theme.dart';

/// A rubber stamp that comes down with a thump: PAID, RELEASED, a due date.
/// It lands when it first appears with [show] on.
class Stamp extends StatefulWidget {
  const Stamp(
    this.text, {
    super.key,
    this.detail,
    this.color,
    this.size = 28,
    this.angle = -.14,
    this.show = true,
    this.onLand,
  });

  /// Short, and in capitals like a real stamp.
  final String text;

  /// A smaller line below, such as the date.
  final String? detail;
  final Color? color;
  final double size;
  final double angle;
  final bool show;
  final VoidCallback? onLand;

  @override
  State<Stamp> createState() => _StampState();
}

class _StampState extends State<Stamp> with SingleTickerProviderStateMixin {
  static const _landsAt = .42;

  late final AnimationController _controller =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 640),
      )..addListener(() {
        if (!_landed && _controller.value >= _landsAt) {
          _landed = true;
          Haptic.success(context);
          widget.onLand?.call();
        }
      });
  bool _landed = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || !widget.show) return;
    _started = true;
    _drop();
  }

  @override
  void didUpdateWidget(Stamp old) {
    super.didUpdateWidget(old);
    if (widget.show && !old.show) {
      _started = true;
      _landed = false;
      _drop();
    } else if (!widget.show && old.show) {
      _controller.value = 0;
    }
  }

  void _drop() =>
      context.calm ? _controller.value = 1 : _controller.forward(from: 0);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.colors.goodText;
    final style = context.type.title.copyWith(
      color: color,
      fontSize: widget.size,
      height: 1.05,
      letterSpacing: widget.size * .06,
      fontWeight: FontWeight.w800,
    );
    final mark = CustomPaint(
      painter: _StampFrame(color, widget.size),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: widget.size * .62,
          vertical: widget.size * .4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.text, style: style, textScaler: TextScaler.noScaling),
            if (widget.detail case final detail?)
              Text(
                detail,
                textScaler: TextScaler.noScaling,
                style: context.type.number.copyWith(
                  color: color,
                  fontSize: widget.size * .46,
                ),
              ),
          ],
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _controller,
      child: mark,
      builder: (context, child) {
        final t = _controller.value;
        final fall = Curves.easeInCubic.transform((t / _landsAt).clamp(0, 1));
        final after = ((t - _landsAt) / (1 - _landsAt)).clamp(0.0, 1.0);
        // Presses in slightly on contact, then settles.
        final press = math.sin(after * math.pi) * .05 * (1 - after);
        return Opacity(
          opacity: (fall * 1.6).clamp(0, 1),
          child: Transform.rotate(
            angle: widget.angle + (1 - fall) * .12,
            child: Transform.scale(
              scale: 1 + (1 - fall) * 1.5 - press,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _StampFrame extends CustomPainter {
  const _StampFrame(this.color, this.size);

  final Color color;
  final double size;

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    RRect frame(double inset, double radius) => RRect.fromRectAndRadius(
      (Offset.zero & s).deflate(inset),
      Radius.circular(radius),
    );
    canvas
      ..drawRRect(frame(size * .05, size * .3), paint..strokeWidth = size * .1)
      ..drawRRect(
        frame(size * .17, size * .2),
        paint..strokeWidth = size * .035,
      );
  }

  @override
  bool shouldRepaint(_StampFrame old) => old.color != color || old.size != size;
}

/// A paper ticket: a body and a stub joined by a perforated line. Set [torn]
/// and the stub tears off.
class PaperTicket extends StatelessWidget {
  const PaperTicket({
    super.key,
    required this.body,
    required this.stub,
    this.torn = false,
    this.color,
    this.stubColor,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget body;
  final Widget stub;
  final bool torn;

  /// Defaults to the panel colour.
  final Color? color;

  /// Defaults to [color].
  final Color? stubColor;
  final EdgeInsets padding;

  static const _notch = 9.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fill = color ?? p.surface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipPath(
          clipper: const _TicketClip(top: false),
          child: ColoredBox(
            color: fill,
            child: Padding(padding: padding, child: body),
          ),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween(end: torn ? 1 : 0),
          duration: context.motion(Motion.scene),
          curve: Motion.enter,
          child: CustomPaint(
            foregroundPainter: _Perforation(
              Color.alphaBlend(p.ink.withValues(alpha: .28), fill),
            ),
            child: ClipPath(
              clipper: const _TicketClip(top: true),
              child: ColoredBox(
                color: stubColor ?? fill,
                child: Padding(padding: padding, child: stub),
              ),
            ),
          ),
          builder: (context, t, child) => Opacity(
            opacity: 1 - t * .45,
            child: Transform.translate(
              offset: Offset(t * 6, t * 16),
              child: Transform.rotate(
                angle: t * .045,
                alignment: Alignment.topLeft,
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Rounded at the outer corners, with half-round notches at the seam.
class _TicketClip extends CustomClipper<Path> {
  const _TicketClip({required this.top});

  /// Whether the seam is along the top edge.
  final bool top;

  @override
  Path getClip(Size size) {
    const outer = Radius.circular(Corners.panel);
    final seam = top ? 0.0 : size.height;
    final card = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: top ? Radius.zero : outer,
          topRight: top ? Radius.zero : outer,
          bottomLeft: top ? outer : Radius.zero,
          bottomRight: top ? outer : Radius.zero,
        ),
      );
    final notches = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(0, seam), radius: PaperTicket._notch),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width, seam),
          radius: PaperTicket._notch,
        ),
      );
    return Path.combine(PathOperation.difference, card, notches);
  }

  @override
  bool shouldReclip(_TicketClip old) => old.top != top;
}

class _Perforation extends CustomPainter {
  const _Perforation(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const gap = 9.0;
    const inset = PaperTicket._notch + 8;
    final n = ((size.width - inset * 2) / gap).floor();
    final step = (size.width - inset * 2) / n;
    for (var i = 0; i <= n; i++) {
      canvas.drawCircle(Offset(inset + i * step, 0), 1.3, paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation old) => old.color != color;
}
