import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'paper_look.dart';
import 'paper_plane.dart';
import 'photo_print.dart';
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
    required this.teacher,
    required this.own,
    this.fresh = false,
  });

  final Homework homework;
  final Submission work;
  final Student student;

  /// Who has it now. Null while nobody teaches them the subject.
  final Person? teacher;

  /// Off when a parent is looking.
  final bool own;

  /// It has only just been sent, so the plane is still on its way.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final teacher = this.teacher;
    final subject = DirectoryStore.subject(homework.subjectId).name;
    final whose = own ? 'Your' : "${student.firstName}'s";
    // It was handed in to someone who has left since.
    final passedOn = teacher?.id != homework.teacherId;
    final marker = teacher?.displayName ?? '$whose next $subject teacher';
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
                  if (teacher == null)
                    SubjectMark(homework.subjectId, size: 52)
                  else
                    Avatar(teacher, size: 52),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Semantics(
            liveRegion: fresh,
            child: Text(
              passedOn ? 'Handed in' : 'Handed in to $marker',
              style: type.title.copyWith(fontSize: 26),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              handedInAt(context, work),
              if (work.isLate(homework)) 'after it was due',
            ].join(', '),
            style: type.row.copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
          Text(switch ((passedOn, own)) {
            (false, true) => 'You will see the marks here.',
            (false, false) => 'The marks will show here once it is marked.',
            (true, true) =>
              '$marker will mark it, and you will see the marks here.',
            (true, false) =>
              '$marker will mark it, and the marks will show here.',
          }, style: type.body.copyWith(color: context.colors.inkSoft)),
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
        PaperLook.plain(context),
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
    paintPlane(
      canvas,
      look,
      nose.position,
      width: 44,
      heading: math.pi / 2 - nose.angle,
    );
  }

  @override
  bool shouldRepaint(_TrailPainter old) => old.t != t || old.look != look;
}

/// The work itself, folded away until someone wants to read it again.
class SentCopy extends StatefulWidget {
  const SentCopy({
    super.key,
    required this.homework,
    required this.work,
    required this.student,
  });

  final Homework homework;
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
                  Sheet.handedIn(
                    work,
                    homework: widget.homework,
                    name: widget.student.name,
                    child: SheetBuilder(
                      work,
                      builder: (context, layout) => Stack(
                        children: [
                          SheetPage(layout, who: widget.student.name),
                          if (work.photo != null)
                            LookCloser(layout, name: widget.student.name),
                        ],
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
