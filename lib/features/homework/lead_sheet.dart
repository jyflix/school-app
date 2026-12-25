import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'paper_look.dart';
import 'ringed_score.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// The page to pick up next, lying at the top of the list.
class NextPage extends StatelessWidget {
  const NextPage({
    super.key,
    required this.homework,
    required this.work,
    required this.own,
    required this.onOpen,
  });

  final Homework homework;
  final Submission? work;

  /// Off for parents, who read but do not write.
  final bool own;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final subject = DirectoryStore.subject(homework.subjectId).name;
    final draft = work?.text.trim() ?? '';
    final started = draft.isNotEmpty || work?.photo != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TopOfPage(
          onTap: onOpen,
          label: '$subject, ${homework.title}',
          corner: _Due(homework.dueOn),
          children: [
            _OnLines(homework.title, type.title.copyWith(fontSize: 25)),
            _OnLines(
              '$subject, about ${unbroken(Fmt.minutes(homework.minutes))}',
              type.small,
            ),
            // Parents hear that it was started, not what it says so far.
            if (own && draft.isNotEmpty)
              _OnLines(draft.replaceAll('\n', ' '), type.body, maxLines: 2)
            else
              _OnLines(
                started ? 'Started' : 'Not started yet',
                type.body.copyWith(color: p.inkFaint),
              ),
          ],
        ),
        if (own)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: AppButton(
              started ? 'Carry on writing' : 'Start writing',
              wide: true,
              icon: Symbols.edit_rounded,
              onPressed: onOpen,
            ),
          ),
      ],
    );
  }
}

/// When it is due, along the top of the page.
class _Due extends StatelessWidget {
  const _Due(this.due);

  final DateTime due;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    final late = due.isBefore(fmt.now);
    final ink = late
        ? p.badText
        : due.difference(fmt.now).inHours < 24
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
            late
                ? 'Was due ${fmt.dayInline(due)}'
                : 'Due ${fmt.dayInline(due)}, ${fmt.time(due)}',
            style: context.type.label.copyWith(color: ink, fontSize: 15.5),
          ),
        ),
      ],
    );
  }
}

/// The newest marks, with the score and the teacher's words on the page.
class NewestMarks extends StatelessWidget {
  const NewestMarks({
    super.key,
    required this.homework,
    required this.work,
    required this.onOpen,
  });

  final Homework homework;
  final Submission work;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final teacher = context.watch<DirectoryStore>().nameOf(
      context.read<HomeworkStore>().markerOf(work),
    );
    return _TopOfPage(
      onTap: onOpen,
      label:
          '${homework.title}, ${Fmt.score(work.score ?? 0)} out of '
          '${homework.points}',
      corner: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FitText(
          '$teacher, ${context.fmt.dayInline(work.returnedAt!)}',
          style: type.label.copyWith(
            color: context.colors.inkSoft,
            fontSize: 15.5,
          ),
        ),
      ),
      children: [
        _OnLines(homework.title, type.title.copyWith(fontSize: 25)),
        Container(
          height: _OnLines.pitchOf(context) * 2,
          padding: const EdgeInsets.only(top: 6),
          alignment: AlignmentDirectional.centerStart,
          child: RingedScore(work.score ?? 0, homework.points, size: 32),
        ),
        if (work.comment.trim().isNotEmpty)
          _OnLines(
            work.comment.trim(),
            type.pen.copyWith(fontSize: 20),
            maxLines: 3,
          ),
      ],
    );
  }
}

/// Words that sit on the ruled lines, whatever their size.
class _OnLines extends StatelessWidget {
  const _OnLines(this.text, this.style, {this.maxLines});

  final String text;
  final TextStyle style;
  final int? maxLines;

  /// From one ruled line to the next, at the phone's text size.
  static double pitchOf(BuildContext context) =>
      SheetLayout.pitchAt(MediaQuery.textScalerOf(context).scale(16) / 16);

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final pitch = pitchOf(context);
    final lined = style.copyWith(
      height: pitch / scaler.scale(style.fontSize!),
      leadingDistribution: TextLeadingDistribution.even,
    );
    // Fonts hold their baselines at different heights.
    final painter = TextPainter(
      text: TextSpan(text: 'x', style: lined),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    painter.dispose();
    return Transform.translate(
      offset: Offset(0, pitch - 5 - baseline),
      child: Text(
        text,
        style: lined,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
    );
  }
}

/// The top half of a sheet, torn off below, resting at a slight angle.
class _TopOfPage extends StatelessWidget {
  const _TopOfPage({
    required this.onTap,
    required this.label,
    required this.corner,
    required this.children,
  });

  final VoidCallback onTap;
  final String label;

  /// Along the top, above the line.
  final Widget corner;

  /// Each as high as a whole number of lines.
  final List<Widget> children;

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
                painter: _TornPaper(look, _OnLines.pitchOf(context)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(40, 0, 18, 34),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: _TornPaper.head,
                        child: Center(child: corner),
                      ),
                      const SizedBox(height: _TornPaper.gap),
                      ...children,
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
  const _TornPaper(this.look, this.pitch);

  final PaperLook look;
  final double pitch;

  static const head = 46.0;

  /// From the line under the head to where the writing starts.
  static const gap = 8.0;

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
    for (var y = head + gap + pitch; y < h; y += pitch) {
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
  bool shouldRepaint(_TornPaper old) => old.look != look || old.pitch != pitch;
}
