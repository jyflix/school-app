import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';
import 'fit.dart';

/// The colour of the school's stamp pad.
const stampInk = Color(0xFF2443B0);

/// Everything printed on one report card.
class ReportCardData {
  ReportCardData({
    required this.school,
    required this.student,
    required this.schoolClass,
    required this.exam,
    required this.lines,
    required this.classOverall,
    required this.unmarked,
    required this.teacher,
    required this.principal,
  });

  /// Gathers one student's report. The exam must have marks for them.
  factory ReportCardData.of(BuildContext context, Student student, Exam exam) {
    final directory = context.read<DirectoryStore>();
    final store = context.read<ExamStore>();
    // Whoever has changed class since still sat it with the old one.
    final schoolClass = directory.classById(
      store.classFor(student.id, exam.id),
    );
    return ReportCardData(
      school: directory.info,
      student: student,
      schoolClass: schoolClass,
      exam: exam,
      lines: store.report(student.id, exam.id),
      classOverall: store.averageBeside(student.id, exam.id)!,
      unmarked: [
        for (final p in store.unmarked(student.id, exam.id))
          DirectoryStore.subject(p.subjectId).name,
      ],
      teacher: classTeacher(directory, schoolClass)?.displayName,
      principal: directory.staffMembers
          .where((s) => s.role == Role.admin)
          .map((s) => s.displayName)
          .firstOrNull,
    );
  }

  final SchoolInfo school;
  final Student student;
  final SchoolClass schoolClass;
  final Exam exam;
  final List<ReportLine> lines;
  final double classOverall;

  /// Names of the subjects that have no mark yet.
  final List<String> unmarked;

  /// The class teacher, or null while the class has none.
  final String? teacher;
  final String? principal;

  /// Only known for the class they are in now.
  int? get roll => student.classId == schoolClass.id ? student.roll : null;

  double get overall =>
      lines.fold(0.0, (sum, l) => sum + l.percent) / lines.length;
}

/// The inside of the letter: who it is about, a line for every subject, and
/// the overall grade stamped at the bottom.
class ReportSheet extends StatelessWidget {
  const ReportSheet(this.data, {super.key, required this.open});

  final ReportCardData data;

  /// Bars fill and the stamp lands once the sheet lies flat.
  final bool open;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ExcludeSemantics(child: _Crest()),
              const SizedBox(width: 10),
              Expanded(child: Text(data.school.name, style: type.heading)),
            ],
          ),
          const SizedBox(height: 18),
          Text(data.student.name, style: type.title),
          const SizedBox(height: 2),
          Text(
            [
              data.schoolClass.label,
              if (data.roll case final roll?) 'roll number $roll',
            ].join(', '),
            style: type.small,
          ),
          Text(
            '${data.exam.name}, ${data.exam.span(context.fmt)}',
            style: type.small,
          ),
          const SizedBox(height: 18),
          Divider(height: 1, color: p.line),
          const SizedBox(height: 14),
          const ExcludeSemantics(child: _Legend()),
          for (final (i, line) in data.lines.indexed)
            _Line(line, open: open, order: i),
          for (final name in data.unmarked) _Unmarked(name),
          const SizedBox(height: 20),
          Divider(height: 1, color: p.line),
          const SizedBox(height: 20),
          _Overall(data, open: open),
        ],
      ),
    );
  }
}

/// The school's sun over its hill, small enough for a letterhead.
class _Crest extends StatelessWidget {
  const _Crest();

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(30),
    painter: _CrestPainter(context.colors),
  );
}

class _CrestPainter extends CustomPainter {
  const _CrestPainter(this.p);

  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas
      ..clipPath(Path()..addOval(box))
      ..drawRect(box, Paint()..color = p.wash)
      ..drawCircle(
        box.center - const Offset(0, 1),
        7,
        Paint()..color = const Color(0xFFFFC93C),
      )
      ..drawOval(
        Rect.fromCenter(
          center: box.bottomCenter,
          width: size.width * 1.4,
          height: size.height * .78,
        ),
        Paint()..color = p.hill,
      );
  }

  @override
  bool shouldRepaint(_CrestPainter old) => old.p != p;
}

/// Says what the small mark on every bar means.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Row(
      children: [
        SizedBox(
          width: 26,
          height: 12,
          child: CustomPaint(
            painter: _BarPainter(
              value: 1,
              average: .5,
              bar: p.series.first,
              track: p.surface,
              mark: p.ink,
              paper: p.surface,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'The mark on each bar is the class average',
            style: context.type.caption,
          ),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.line, {required this.open, required this.order});

  final ReportLine line;
  final bool open;
  final int order;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final name = DirectoryStore.subject(line.paper.subjectId).name;
    final max = line.paper.maxMarks;
    final score = Fmt.score(line.score), average = line.classAverage.round();
    final place = '${ordinal(line.rank)} of ${line.outOf}';
    return Semantics(
      container: true,
      label:
          '$name, $score out of $max, grade ${line.grade}. '
          'Class average $average. $place in the class.',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(name, style: type.row)),
                const SizedBox(width: 8),
                Text(score, style: type.number.copyWith(fontSize: 21)),
                if (max != 100) Text('/$max', style: type.small),
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(33),
                  child: Text(
                    line.grade,
                    textAlign: TextAlign.end,
                    style: type.heading,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(end: open ? 1 : 0),
              duration: context.motion(Motion.scene + Motion.stagger * order),
              curve: Motion.enter,
              builder: (context, t, _) => SizedBox(
                height: 13,
                child: CustomPaint(
                  painter: _BarPainter(
                    value: line.score / max * t,
                    average: line.classAverage / max,
                    bar: p.series.first,
                    track: p.ink.withValues(alpha: p.isDark ? .13 : .07),
                    mark: p.ink,
                    paper: p.surface,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text('Class average $average', style: type.caption),
                Text(place, style: type.caption),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A subject the report is still waiting for.
class _Unmarked extends StatelessWidget {
  const _Unmarked(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: 17),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(
            name,
            style: context.type.row.copyWith(color: context.colors.inkSoft),
          ),
          Text('No mark yet', style: context.type.small),
        ],
      ),
    ),
  );
}

/// A thin bar with the class average as a small upright mark across it.
class _BarPainter extends CustomPainter {
  const _BarPainter({
    required this.value,
    required this.average,
    required this.bar,
    required this.track,
    required this.mark,
    required this.paper,
  });

  final double value;
  final double average;
  final Color bar;
  final Color track;
  final Color mark;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    const thick = 7.0;
    final y = (size.height - thick) / 2;
    RRect strip(double share) => RRect.fromRectAndCorners(
      Rect.fromLTWH(0, y, size.width * share, thick),
      topRight: const Radius.circular(3.5),
      bottomRight: const Radius.circular(3.5),
    );
    canvas
      ..drawRRect(strip(1), Paint()..color = track)
      ..drawRRect(strip(value.clamp(0, 1)), Paint()..color = bar);
    final x = size.width * average.clamp(0, 1);
    // A sliver of paper on both sides keeps the mark clear of the bar.
    canvas
      ..drawRect(Rect.fromLTWH(x - 3.25, y, 6.5, thick), Paint()..color = paper)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 1.25, 0, 2.5, size.height),
          const Radius.circular(1.25),
        ),
        Paint()..color = mark,
      );
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value ||
      old.average != average ||
      old.bar != bar ||
      old.mark != mark;
}

class _Overall extends StatelessWidget {
  const _Overall(this.data, {required this.open});

  final ReportCardData data;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final gap = data.overall.round() - data.classOverall.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Overall', style: type.small),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${data.overall.round()}%',
                        style: type.figure.copyWith(fontSize: 56, height: 1.1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                label: 'Overall grade ${gradeFor(data.overall)}',
                excludeSemantics: true,
                child: Stamp(
                  gradeFor(data.overall),
                  detail: 'OVERALL',
                  size: 40,
                  angle: .12,
                  color: context.colors.isDark
                      ? const Color(0xFF9DB2FF)
                      : stampInk,
                  show: open,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(switch (gap) {
          0 => 'The same as the class average',
          > 0 =>
            '${Fmt.count(gap, 'point')} above the class average of '
                '${data.classOverall.round()}%',
          _ =>
            '${Fmt.count(-gap, 'point')} below the class average of '
                '${data.classOverall.round()}%',
        }, style: type.small),
      ],
    );
  }
}
