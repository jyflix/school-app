import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'marked_sheet.dart';
import 'paper_look.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// The page to pick up next, lying at the top of the list.
class NextPage extends StatelessWidget {
  const NextPage({
    super.key,
    required this.homework,
    required this.work,
    required this.own,
  });

  final Homework homework;
  final Submission? work;

  /// Off for parents, who read but do not write.
  final bool own;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final due = homework.dueOn;
    final late = due.isBefore(fmt.now);
    final subject = DirectoryStore.subject(homework.subjectId).name;
    final draft = work?.text.trim() ?? '';
    final started = draft.isNotEmpty || work?.photo != null;
    void open() => context.open(Feature.homework, arg: homework.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TopOfPage(
          onTap: open,
          label: '$subject, ${homework.title}',
          corner: _Due(
            late
                ? 'Was due ${fmt.dayInline(due)}'
                : 'Due ${fmt.dayInline(due)}, ${fmt.time(due)}',
            late: late,
            close: due.difference(fmt.now).inHours < 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(homework.title, style: type.title.copyWith(fontSize: 25)),
              const SizedBox(height: 6),
              Text(
                '$subject, about ${Fmt.minutes(homework.minutes)}',
                style: type.small,
              ),
              const SizedBox(height: 14),
              // Parents hear that it was started, not what it says so far.
              if (own && draft.isNotEmpty)
                Text(
                  draft.replaceAll('\n', ' '),
                  style: type.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                )
              else
                Text(
                  started ? 'Started' : 'Not started yet',
                  style: type.body.copyWith(color: p.inkFaint),
                ),
            ],
          ),
        ),
        if (own)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: AppButton(
              started ? 'Carry on writing' : 'Start writing',
              wide: true,
              icon: Symbols.edit_rounded,
              onPressed: open,
            ),
          ),
      ],
    );
  }
}

/// When it is due, along the top of the page.
class _Due extends StatelessWidget {
  const _Due(this.text, {required this.late, required this.close});

  final String text;
  final bool late;
  final bool close;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final ink = late
        ? p.badText
        : close
        ? p.warnText
        : p.inkSoft;
    return Row(
      children: [
        Icon(
          late ? Symbols.error_rounded : Symbols.schedule_rounded,
          size: 20,
          fill: 1,
          color: ink,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: FitText(
            text,
            style: context.type.label.copyWith(color: ink, fontSize: 15.5),
          ),
        ),
      ],
    );
  }
}

/// The newest marks, with the score and the teacher's words on the page.
class NewestMarks extends StatelessWidget {
  const NewestMarks({super.key, required this.homework, required this.work});

  final Homework homework;
  final Submission work;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final teacher = context.watch<DirectoryStore>().nameOf(homework.teacherId);
    return _TopOfPage(
      onTap: () => context.open(Feature.homework, arg: homework.id),
      label:
          '${homework.title}, ${Fmt.score(work.score ?? 0)} out of '
          '${homework.points}',
      corner: FitText(
        '$teacher, ${context.fmt.dayInline(work.returnedAt!)}',
        style: type.label.copyWith(
          color: context.colors.inkSoft,
          fontSize: 15.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(homework.title, style: type.title.copyWith(fontSize: 25)),
          const SizedBox(height: 14),
          RingedScore(work.score ?? 0, homework.points, size: 32),
          if (work.comment.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              work.comment.trim(),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: type.pen.copyWith(fontSize: 20),
            ),
          ],
        ],
      ),
    );
  }
}

/// The top half of a sheet, resting at a slight angle.
class _TopOfPage extends StatelessWidget {
  const _TopOfPage({
    required this.onTap,
    required this.label,
    required this.corner,
    required this.child,
  });

  final VoidCallback onTap;
  final String label;

  /// Along the top, above the line.
  final Widget corner;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = PaperLook.of(context);
    return Pressable(
      onTap: onTap,
      label: label,
      dip: .985,
      radius: 6,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Transform.rotate(
          angle: -.014,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Sheet.maxWidth),
              child: CustomPaint(
                painter: _TornPaper(look),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(40, 0, 18, 34),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: _TornPaper.head,
                        ),
                        child: Center(heightFactor: 1, child: corner),
                      ),
                      const SizedBox(height: 16),
                      child,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ruled paper torn off across the bottom.
class _TornPaper extends CustomPainter {
  const _TornPaper(this.look);

  final PaperLook look;

  static const head = 46.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final edge = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h - 9);
    const teeth = 22;
    for (var i = 1; i <= teeth; i++) {
      // Uneven, the way paper tears, but the same every time.
      final deep = (i * 7919 % 11) / 11 * 9 + (i.isEven ? 3 : 0);
      edge.lineTo(w - w * i / teeth, h - deep);
    }
    edge.close();
    canvas
      ..save()
      ..clipPath(edge)
      ..drawPath(edge, Paint()..color = look.face);
    final line = Paint()
      ..color = look.rule
      ..strokeWidth = 1;
    for (var y = head + SheetLayout.pitch; y < h; y += SheetLayout.pitch) {
      canvas.drawLine(Offset(0, y), Offset(w, y), line);
    }
    line
      ..color = look.margin
      ..strokeWidth = 1.2;
    canvas
      ..drawLine(const Offset(0, head), Offset(w, head), line)
      ..drawLine(const Offset(28, 0), Offset(28, h), line)
      ..restore()
      ..drawPath(
        edge,
        Paint()
          ..color = look.edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
  }

  @override
  bool shouldRepaint(_TornPaper old) => old.look != look;
}
