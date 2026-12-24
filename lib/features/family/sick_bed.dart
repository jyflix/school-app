import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// A bed in the sick bay. Someone resting makes a small hill of the blanket,
/// which rises and falls as they breathe.
class SickBed extends StatelessWidget {
  const SickBed({super.key, this.visit, this.onTap});

  /// Null for a bed that is made and empty.
  final HealthVisit? visit;
  final VoidCallback? onTap;

  static const _pillow = 92.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final v = visit;
    final person = v == null
        ? null
        : context.watch<DirectoryStore>().find(v.studentId);
    final allergies = person is Student ? person.allergies : const <String>[];
    final text = v == null
        ? Text('Free', style: type.row.copyWith(color: p.inkSoft))
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                person?.name ?? 'A student who has left',
                style: type.heading.copyWith(color: Colors.white),
              ),
              Text(
                '${v.complaint}, since ${context.fmt.time(v.at)}',
                style: type.small.copyWith(
                  color: Colors.white.withValues(alpha: .88),
                ),
              ),
              if (allergies.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Symbols.warning_rounded,
                        size: 17,
                        fill: 1,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Allergic to ${Fmt.list(allergies).toLowerCase()}',
                          style: type.small.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
    final bed = Loop(
      period: const Duration(milliseconds: 4200),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          _pillow + 22,
          v == null ? 22 : 26,
          26,
          v == null ? 58 : 46,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: v == null ? 0 : 58),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            heightFactor: 1,
            child: text,
          ),
        ),
      ),
      builder: (context, t, child) => CustomPaint(
        painter: _BedPainter(
          colors: p,
          breath: v == null ? null : math.sin(t * math.pi * 2) * .5 + .5,
        ),
        child: Stack(
          children: [
            child!,
            if (v != null)
              PositionedDirectional(
                start: 24,
                bottom: 40,
                child: Avatar(person, size: 56),
              ),
          ],
        ),
      ),
    );
    if (onTap == null) return bed;
    return Pressable(onTap: onTap, dip: .985, child: bed);
  }
}

class _BedPainter extends CustomPainter {
  const _BedPainter({required this.colors, required this.breath});

  final Palette colors;

  /// 0 to 1 while someone is in it; null for an empty bed.
  final double? breath;

  @override
  void paint(Canvas canvas, Size s) {
    final p = colors;
    final w = s.width, h = s.height;
    final wood = Paint()
      ..color = p.isDark ? const Color(0xFF6B543F) : const Color(0xFFC99C6C);
    final sheet = Paint()
      ..color = p.isDark ? const Color(0xFF4A4F5C) : const Color(0xFFFFFFFF);
    final edge = Paint()
      ..color = p.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final pillow = Paint()
      ..color = p.isDark ? const Color(0xFF6A7080) : const Color(0xFFE6EAF2);
    RRect box(double l, double t, double r, double b, double radius) =>
        RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));

    final board = h - 30;
    canvas
      ..drawRRect(box(14, board, 24, h, 3), wood)
      ..drawRRect(box(w - 24, board, w - 14, h, 3), wood)
      ..drawRRect(box(0, h - 104, 13, h - 12, 6), wood)
      ..drawRRect(box(w - 11, h - 62, w, h - 12, 5), wood)
      ..drawRRect(box(6, h - 28, w - 5, h - 12, 5), wood)
      ..drawRRect(box(11, h - 46, w - 10, h - 24, 9), sheet)
      ..drawRRect(box(11, h - 46, w - 10, h - 24, 9), edge)
      ..drawRRect(box(17, h - 62, 90, h - 42, 10), pillow);

    final blanket = Paint()..color = p.hill;
    final breath = this.breath;
    if (breath == null) {
      // Made up flat, with the end turned down.
      canvas.drawRRect(
        box(100, h - 50, w - 10, h - 24, 9),
        Paint()..color = p.wash,
      );
      return;
    }
    final top = 5 + (1 - breath) * 3;
    canvas.drawPath(
      Path()
        ..moveTo(92, h - 24)
        ..cubicTo(90, h * .55, 94, top + 6, 128, top + 1)
        ..cubicTo(w * .55, top - 3, w * .74, top + 2, w - 34, top + 14)
        ..quadraticBezierTo(w - 10, top + 24, w - 10, h - 40)
        ..lineTo(w - 10, h - 33)
        ..quadraticBezierTo(w - 10, h - 24, w - 20, h - 24)
        ..close(),
      blanket,
    );
  }

  @override
  bool shouldRepaint(_BedPainter old) =>
      old.breath != breath || old.colors != colors;
}
