import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'receipt.dart';

/// Prints a receipt: paper climbs out of a slot a line at a time, is cut, and is
/// stamped. The printer then turns into the buttons for what to do next.
///
/// It is as wide and as tall as a [SlideAction], and starts in the same colour,
/// so it can take the place of the one that was just slid across.
class ReceiptPrinter extends StatefulWidget {
  const ReceiptPrinter(this.payment, {super.key});

  final Payment payment;

  @override
  State<ReceiptPrinter> createState() => _ReceiptPrinterState();
}

class _ReceiptPrinterState extends State<ReceiptPrinter>
    with TickerProviderStateMixin {
  /// How far below the printer's top edge the paper comes out.
  static const _slot = 11.0;
  static const _lines = 9;

  // When each part starts, as a share of the whole.
  static const _feedFrom = .12;
  static const _feedTo = .86;

  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1750),
  )..addListener(_listen);

  /// From the stamp landing to the buttons being ready.
  late final _after = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..addListener(_followSlot);
  int _line = 0;
  bool _stamp = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.calm) {
      _stamp = true;
      _run.value = 1;
      _after.value = 1;
    } else {
      _run.forward();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    _after.dispose();
    super.dispose();
  }

  void _listen() {
    final line = (_fed(_run.value) * _lines).floor();
    if (line != _line) {
      _line = line;
      if (line < _lines) Haptic.tick(context);
    }
    if (_run.value == 1 && !_stamp) setState(() => _stamp = true);
    _followSlot();
  }

  /// On a short screen the paper outgrows the sheet. Stay with the slot, where
  /// something is happening.
  void _followSlot() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final sheet = Scrollable.maybeOf(context)?.position;
    if (sheet == null || !sheet.hasContentDimensions) return;
    if (sheet.pixels < sheet.maxScrollExtent) {
      sheet.jumpTo(sheet.maxScrollExtent);
    }
  });

  void _stamped() {
    if (_after.isDismissed) _after.forward();
  }

  /// How much of the paper is out. It comes in jerks, one line at a time.
  static double _fed(double t) {
    final at = ((t - _feedFrom) / (_feedTo - _feedFrom)).clamp(0.0, 1.0);
    final line = (at * _lines).floor();
    if (line >= _lines) return 1;
    final step = ((at * _lines - line) / .72).clamp(0.0, 1.0);
    return (line + Motion.move.transform(step)) / _lines;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    liveRegion: true,
    label: _stamp ? 'Paid. Your receipt is ready.' : 'Printing your receipt',
    child: AnimatedBuilder(
      animation: Listenable.merge([_run, _after]),
      child: Receipt(widget.payment),
      builder: (context, paper) {
        final t = _run.value;
        // The cut: the paper jumps free of the slot.
        final free = Motion.pop.transform(
          ((t - _feedTo) / (1 - _feedTo)).clamp(0, 1),
        );
        // The paper gives a little under the stamp.
        final give = math.sin((_after.value * 2.6).clamp(0, 1) * math.pi) * 4;
        // Painted from the bottom up, so the paper comes out in front of the
        // printer.
        return Column(
          verticalDirection: VerticalDirection.up,
          mainAxisSize: MainAxisSize.min,
          children: [
            // As tall as the printer, so nothing moves when the buttons take its
            // place.
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 62),
              child: _printer(context),
            ),
            SizedBox(height: math.max(0, free * 18)),
            Transform.translate(
              offset: Offset(0, _slot * (1 - free) + give),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      widthFactor: 1,
                      heightFactor: _fed(t),
                      child: paper,
                    ),
                  ),
                  if (_stamp) ReceiptStamp(widget.payment, onLand: _stamped),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  /// The printer, with the buttons it turns into waiting underneath.
  Widget _printer(BuildContext context) {
    final p = context.colors;
    final shape = Motion.enter.transform((_run.value / _feedFrom).clamp(0, 1));
    // Holds still while the stamp settles, then moves, then lets go.
    double part(double from, double to) =>
        ((_after.value - from) / (to - from)).clamp(0, 1);
    final gone = Motion.move.transform(part(.25, .88));
    final ready = _after.value == 1;
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        IgnorePointer(
          ignoring: !ready,
          child: ExcludeSemantics(
            excluding: !ready,
            child: Opacity(
              opacity: part(.5, 1),
              child: ReceiptActions(widget.payment),
            ),
          ),
        ),
        if (!ready)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 62,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: 1 - part(.88, 1),
                child: CustomPaint(
                  painter: _PrinterPainter(
                    button: p.accent,
                    body: p.hillShade,
                    shape: shape,
                    gone: gone,
                    side: ButtonPair.isRoomy(context),
                  ),
                  child: Opacity(
                    opacity: (shape - gone * 3).clamp(0, 1),
                    child: const _PrinterLabel(),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PrinterLabel extends StatelessWidget {
  const _PrinterLabel();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const LiveDot(),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            'Printing your receipt',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.3),
            style: context.type.label.copyWith(color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

/// A small desktop printer seen from the front.
class _PrinterPainter extends CustomPainter {
  const _PrinterPainter({
    required this.button,
    required this.body,
    required this.shape,
    required this.gone,
    required this.side,
  });

  final Color button;
  final Color body;

  /// From the filled slider it takes the place of (0) to a printer (1).
  final double shape;

  /// From a printer (0) to the main button (1).
  final double gone;

  /// Whether that button is the right half of a pair, or the full width.
  final bool side;

  @override
  void paint(Canvas canvas, Size size) {
    double mix(double a, double b, double t) => a + (b - a) * t;
    final slider = (Offset.zero & size).deflate(5);
    final done = side
        ? Rect.fromLTRB(size.width / 2 + ButtonPair.gap / 2, 0, size.width, 54)
        : Rect.fromLTWH(0, 0, size.width, 54);
    final box = Rect.lerp(
      Rect.lerp(slider, Offset.zero & size, shape),
      done,
      gone,
    )!;
    final radius = mix(mix(slider.height / 2, 18, shape), Corners.tile, gone);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(radius)),
      Paint()
        ..color = Color.lerp(Color.lerp(button, body, shape), button, gone)!,
    );
    final open = shape * (1 - gone * 2).clamp(0, 1);
    if (open == 0) return;
    final slot = Rect.fromCenter(
      center: Offset(size.width / 2, _ReceiptPrinterState._slot),
      width: math.min(Receipt.width + 24, size.width - 24) * open,
      height: 7,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(slot, const Radius.circular(3.5)),
      Paint()..color = Color.lerp(body, Colors.black, .55)!,
    );
  }

  @override
  bool shouldRepaint(_PrinterPainter old) =>
      old.shape != shape ||
      old.gone != gone ||
      old.button != button ||
      old.body != body ||
      old.side != side;
}
