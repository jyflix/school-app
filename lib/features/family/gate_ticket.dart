import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'ticket_halves.dart';
import 'ticket_printer.dart';
import 'ticket_shape.dart';

/// A gate pass, drawn as the paper ticket it stands for.
///
/// When the front desk uses it, the stub tears off along its holes and the body
/// is stamped. When it is cancelled, a line goes through it.
class GateTicket extends StatefulWidget {
  const GateTicket(
    this.pass, {
    super.key,
    required this.foot,
    this.printed = false,
    this.replay = false,
    this.onOpenCode,
  });

  final GatePass pass;

  /// What stands under the ticket. It waits until a torn stub is out of the way.
  final Widget foot;

  /// Comes out of a slot, for a pass made a moment ago.
  final bool printed;

  /// Tears once more on opening, for someone who was not looking when it
  /// happened.
  final bool replay;

  /// Shows the code full screen.
  final VoidCallback? onOpenCode;

  @override
  State<GateTicket> createState() => _GateTicketState();
}

class _GateTicketState extends State<GateTicket> with TickerProviderStateMixin {
  late final _tear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _strike = AnimationController(vsync: this, duration: Motion.scene);
  late final _print = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );

  /// Waits for the page to arrive before replaying the tear.
  late final _lead =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..addStatusListener((s) {
        if (s.isCompleted) _tear.forward();
      });

  /// Keeps the drawn code as it is while the ticket around it changes shape.
  final _code = GlobalKey();

  static const _ripped = .4;
  static const _stampAt = .62;
  static const _clear = .8;
  bool _started = false;
  bool _stamped = false;
  int _pops = 0;

  @override
  void initState() {
    super.initState();
    _tear.addListener(_follow);
  }

  /// The holes give way one after another under the finger, then the stamp comes
  /// down.
  void _follow() {
    final pops = (_tear.value / _ripped * 4).floor().clamp(0, 4);
    if (pops > _pops && _tear.isAnimating) Haptic.tick(context);
    _pops = pops;
    final stamped = _tear.value >= _stampAt;
    if (stamped != _stamped) setState(() => _stamped = stamped);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final calm = context.calm;
    if (widget.printed && !calm) {
      _print.forward();
    } else {
      _print.value = 1;
    }
    switch (widget.pass.state) {
      case PassState.active:
        break;
      case PassState.used when widget.replay && !calm:
        _lead.forward();
      case PassState.used:
        _stamped = true;
        _tear.value = 1;
      case PassState.cancelled:
        _strike.value = 1;
    }
  }

  @override
  void didUpdateWidget(GateTicket old) {
    super.didUpdateWidget(old);
    if (old.pass.state == widget.pass.state) return;
    final calm = context.calm;
    switch (widget.pass.state) {
      case PassState.used when calm:
        _stamped = true;
        _tear.value = 1;
      case PassState.used:
        _tear.forward();
      case PassState.cancelled:
        calm ? _strike.value = 1 : _strike.forward();
      case PassState.active:
        break;
    }
  }

  @override
  void dispose() {
    _tear.dispose();
    _strike.dispose();
    _print.dispose();
    _lead.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final used = widget.pass.state == PassState.used;
    final body = ClipPath(
      clipper: const TicketHalf(seamOnTop: false),
      child: TicketBody(widget.pass, stamped: _stamped),
    );
    final stub = CustomPaint(
      foregroundPainter: TicketEdge(paperEdge(p), seamOnTop: true),
      child: ClipPath(
        clipper: const TicketHalf(seamOnTop: true),
        child: TicketStub(
          widget.pass,
          codeKey: _code,
          onOpen: widget.onOpenCode,
        ),
      ),
    );
    return AnimatedBuilder(
      animation: Listenable.merge([_tear, _strike, _print]),
      builder: (context, _) {
        final struck = Motion.move.transform(_strike.value);
        Widget ticket = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [body, if (_tear.value < 1) _fallingStub(stub)],
        );
        if (struck > 0) {
          ticket = CustomPaint(
            foregroundPainter: StrikeLine(struck, p.bad),
            child: ColorFiltered(colorFilter: _fade(struck), child: ticket),
          );
        }
        if (_print.value < 1) ticket = TicketPrinter(_print.value, ticket);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ticket,
            AnimatedOpacity(
              opacity: used && _tear.value < _clear ? 0 : 1,
              duration: context.motion(Motion.quick),
              child: widget.foot,
            ),
          ],
        );
      },
    );
  }

  /// Rips from the left while the right corner still holds, then drops.
  Widget _fallingStub(Widget stub) {
    final t = _tear.value;
    final rip = Curves.easeInOut.transform((t / _ripped).clamp(0, 1));
    final fall = Curves.easeInQuad.transform(
      ((t - _ripped) / (1 - _ripped)).clamp(0, 1),
    );
    final room = 1 - Motion.move.transform(((t - .55) / .45).clamp(0, 1));
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: room,
      child: Opacity(
        opacity: (1.15 - fall * 1.4).clamp(0, 1),
        child: Transform.translate(
          offset: Offset(-22 * fall, 270 * fall),
          child: Transform.rotate(
            angle: -.105 * rip - .32 * fall,
            alignment: Alignment.topRight,
            child: stub,
          ),
        ),
      ),
    );
  }

  /// Drains the colour by [t], down to a fifth of it.
  static ColorFilter _fade(double t) {
    final s = 1 - t * .82;
    const r = .2126, g = .7152, b = .0722;
    return ColorFilter.matrix([
      r + (1 - r) * s, g - g * s, b - b * s, 0, 0, //
      r - r * s, g + (1 - g) * s, b - b * s, 0, 0, //
      r - r * s, g - g * s, b + (1 - b) * s, 0, 0, //
      0, 0, 0, 1, 0,
    ]);
  }
}
