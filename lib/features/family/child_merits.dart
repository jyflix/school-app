import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// The last few merits and what each one was for.
class RecentMerits extends StatelessWidget {
  const RecentMerits(this.child, {super.key});

  final Student child;

  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final merits = context
        .watch<RecognitionStore>()
        .meritsFor(child.id)
        .take(_shown);
    if (merits.isEmpty) {
      return Text(
        'None yet. Teachers give them for good work and kindness, and they '
        'show up here.',
        style: type.body.copyWith(color: context.colors.inkSoft),
      );
    }
    return Rows(
      indent: 58,
      children: [
        for (final m in merits)
          RowTile(
            leading: _Points(m.points),
            title: m.reason,
            subtitle:
                '${directory.nameOf(m.givenBy)}, '
                '${context.fmt.dayInline(m.at)}',
            onTap: () => context.open(Feature.achievements, arg: child.id),
          ),
      ],
    );
  }
}

/// Points in a star, or a plain round mark for a setback.
class _Points extends StatelessWidget {
  const _Points(this.points);

  final int points;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final up = points > 0;
    return Semantics(
      label: Fmt.count(points, 'point'),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 44,
        child: CustomPaint(
          painter: _StarPainter(up ? p.wash : p.tint(p.bad), star: up),
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Center(
              child: Text(
                up ? '+$points' : '$points',
                textScaler: TextScaler.noScaling,
                style: context.type.number.copyWith(
                  color: up ? p.accent : p.badText,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  const _StarPainter(this.color, {required this.star});

  final Color color;
  final bool star;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(const Offset(0, 1));
    final r = size.width / 2;
    final paint = Paint()
      ..color = color
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 5;
    if (!star) {
      canvas.drawCircle(c, r - 3, paint);
      return;
    }
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final reach = i.isEven ? r * .98 : r * .62;
      final at = c + Offset(math.cos(a), math.sin(a)) * reach;
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    path.close();
    canvas
      ..drawPath(path, paint)
      // A round join softens the points.
      ..drawPath(path, paint..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.color != color || old.star != star;
}
