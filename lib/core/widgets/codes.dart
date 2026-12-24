import 'package:barcode/barcode.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';

/// A QR code or barcode, drawn in black on white so scanners can read it. Its
/// squares spread out from the middle when it appears.
class CodeView extends StatelessWidget {
  /// A square QR code.
  const CodeView.qr(this.data, {super.key, double size = 200, this.label})
    : width = size,
      height = size,
      _isQr = true;

  /// A striped barcode, for book labels and ID cards.
  const CodeView.bars(
    this.data, {
    super.key,
    this.width = 220,
    this.height = 56,
    this.label,
  }) : _isQr = false;

  final String data;
  final double width;
  final double height;
  final String? label;
  final bool _isQr;

  @override
  Widget build(BuildContext context) {
    final code = _isQr ? Barcode.qrCode() : Barcode.code128();
    final pad = _isQr ? width * .06 : 10.0;
    final marks = [
      for (final e in code.make(
        data,
        width: width - pad * 2,
        height: height - pad * 2,
      ))
        if (e is BarcodeBar && e.black)
          Rect.fromLTWH(e.left + pad, e.top + pad, e.width, e.height),
    ];
    return Semantics(
      image: true,
      label: label ?? (_isQr ? 'QR code' : 'Barcode $data'),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(data),
        tween: Tween(begin: 0, end: 1),
        duration: context.motion(const Duration(milliseconds: 900)),
        builder: (context, t, _) => CustomPaint(
          size: Size(width, height),
          painter: _CodePainter(marks, t),
        ),
      ),
    );
  }
}

class _CodePainter extends CustomPainter {
  const _CodePainter(this.marks, this.t);

  final List<Rect> marks;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      Paint()..color = Colors.white,
    );
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    if (t == 1) {
      for (final m in marks) {
        canvas.drawRect(m, ink);
      }
      return;
    }
    ink.isAntiAlias = true;
    final center = size.center(Offset.zero);
    final reach = center.distance;
    for (final m in marks) {
      final wait = (m.center - center).distance / reach * .6;
      final grown = Motion.enter.transform(((t - wait) / .4).clamp(0, 1));
      if (grown == 0) continue;
      canvas.drawRect(
        Rect.fromCenter(
          center: m.center,
          width: m.width * grown,
          height: m.height * grown,
        ),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_CodePainter old) => old.t != t || old.marks != marks;
}
