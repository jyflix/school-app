import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'paper_look.dart';
import 'plane_fold.dart';
import 'plane_folder.dart';

/// Draws a finished paper plane. [at] is just behind its nose, and a [heading]
/// of 0 points up.
void paintPlane(
  Canvas canvas,
  PaperLook look,
  Offset at, {
  required double width,
  double heading = 0,
}) {
  final sheet = Size(width, width * PlaneFolder.tallest);
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(heading)
    ..translate(-sheet.width / 2, -sheet.height * .3);
  PlaneFolder(size: sheet, look: look).paint(canvas, _banking);
  canvas.restore();
}

const _banking = PlaneFold(
  tuck: 1,
  corners: 1,
  edges: 1,
  half: 1,
  wings: 1,
  lean: -.8,
);

/// A small paper plane on its way, for work that has been handed in.
class PaperPlane extends StatelessWidget {
  const PaperPlane({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _PlanePainter(PaperLook.plain(context)),
    ),
  );
}

class _PlanePainter extends CustomPainter {
  const _PlanePainter(this.look);

  final PaperLook look;

  @override
  void paint(Canvas canvas, Size size) => paintPlane(
    canvas,
    look,
    Offset(size.width * .6, size.height * .4),
    width: size.width * .78,
    heading: math.pi / 4,
  );

  @override
  bool shouldRepaint(_PlanePainter old) => old.look != look;
}
