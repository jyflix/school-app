import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'paper_look.dart';
import 'plane_fold.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// What stays behind once work is handed in: where it went, when, and what
/// happens next.
class HandedIn extends StatelessWidget {
  const HandedIn({
    super.key,
    required this.homework,
    required this.work,
    required this.student,
    required this.own,
    this.fresh = false,
  });

  final Homework homework;
  final Submission work;
  final Student student;

  /// Off when a parent is looking.
  final bool own;

  /// It has only just been sent, so the plane is still on its way.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final directory = context.watch<DirectoryStore>();
    final teacher = directory.find(homework.teacherId);
    final name = directory.nameOf(homework.teacherId);
    return Reveal(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: SizedBox(
              height: 132,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Avatar(student, size: 52),
                  Expanded(child: _Trail(fresh: fresh)),
                  if (teacher != null) Avatar(teacher, size: 52),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Semantics(
            liveRegion: fresh,
            child: Text(
              'Handed in to $name',
              style: type.title.copyWith(fontSize: 26),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.fmt.dayTime(work.submittedAt!),
            style: type.row.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          Text(
            own
                ? 'You will see the marks here.'
                : 'The marks will show here once it is marked.',
            style: type.body.copyWith(color: context.colors.inkSoft),
          ),
        ],
      ),
    );
  }
}

/// A dotted path from one person to the other, with the plane near the end.
class _Trail extends StatelessWidget {
  const _Trail({required this.fresh});

  final bool fresh;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: fresh ? 0 : 1, end: 1),
    duration: context.motion(const Duration(milliseconds: 1500)),
    curve: const Interval(.42, 1, curve: Curves.easeInOutCubic),
    builder: (context, t, _) => CustomPaint(
      size: Size.infinite,
      painter: _TrailPainter(
        t,
        PaperLook.of(context),
        context.colors.inkFaint,
      ),
    ),
  );
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter(this.t, this.look, this.dots);

  final double t;
  final PaperLook look;
  final Color dots;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    // Leaves from the first face, loops once and comes down on the other.
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(6, h - 34)
      ..cubicTo(w * .3, h - 38, w * .62, h * .5, w * .52, h * .2)
      ..cubicTo(w * .46, h * .02, w * .3, h * .14, w * .37, h * .34)
      ..cubicTo(w * .46, h * .58, w * .74, h * .2, w - 20, h - 62);
    final metric = path.computeMetrics().first;
    final reach = metric.length * t;
    final dot = Paint()..color = dots.withValues(alpha: .7);
    for (var d = 0.0; d < reach - 24; d += 10) {
      canvas.drawCircle(metric.getTangentForOffset(d)!.position, 1.7, dot);
    }
    final nose = metric.getTangentForOffset(reach)!;
    const sheet = Size(44, 58);
    canvas
      ..save()
      ..translate(nose.position.dx, nose.position.dy)
      ..rotate(math.pi / 2 - nose.angle)
      ..translate(-sheet.width / 2, -sheet.height * .3);
    PlaneFolder(size: sheet, look: look).paint(
      canvas,
      const PlaneFold(
        tuck: 1,
        corners: 1,
        edges: 1,
        half: 1,
        wings: 1,
        lean: -.8,
      ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrailPainter old) => old.t != t || old.look != look;
}

/// The work itself, folded away until someone wants to read it again.
class SentCopy extends StatefulWidget {
  const SentCopy({super.key, required this.work, required this.student});

  final Submission work;
  final Student student;

  @override
  State<SentCopy> createState() => _SentCopyState();
}

class _SentCopyState extends State<SentCopy> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final work = widget.work;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              _open ? 'Put the copy away' : 'Read what was handed in',
              kind: ButtonKind.soft,
              small: true,
              icon: _open
                  ? Symbols.expand_less_rounded
                  : Symbols.description_rounded,
              onPressed: () => setState(() => _open = !_open),
            ),
          ),
          Unfold(
            open: _open,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Sheet(
                    name: widget.student.name,
                    date: context.fmt.shortDate(work.submittedAt!),
                    child: SheetBuilder(
                      text: work.text,
                      photo: work.photo != null,
                      builder: (context, layout) => SheetPage(
                        layout,
                        photo: work.photo,
                        who: widget.student.name,
                      ),
                    ),
                  ),
                  WordsLarge(work.text),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
