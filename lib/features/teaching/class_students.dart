import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'student_flags.dart';

/// How a class has done in this teacher's subjects, exam by exam.
class ClassAverage extends StatelessWidget {
  const ClassAverage(this.classId, {super.key, required this.subjectIds});

  final String classId;

  /// Empty shows the average across every subject.
  final List<String> subjectIds;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ExamStore>();
    final exams = store.published;
    final subjects = [
      for (final id in subjectIds)
        if (DirectoryStore.examSubjects.contains(id)) id,
    ];
    double? average(String examId, String subjectId) {
      final paper = store
          .papers(examId: examId, classId: classId, subjectId: subjectId)
          .firstOrNull;
      if (paper == null || store.marksFor(paper.id).isEmpty) return null;
      return store.average(paper.id) / paper.maxMarks * 100;
    }

    final series = subjects.isEmpty
        ? [
            ChartSeries('All subjects', [
              for (final e in exams) store.classOverall(classId, e.id),
            ]),
          ]
        : [
            for (final id in subjects)
              ChartSeries(DirectoryStore.subject(id).name, [
                for (final e in exams) average(e.id, id),
              ], color: subjects.length == 1 ? context.colors.accent : null),
          ];
    final known = [for (final v in series.first.values) ?v];
    if (known.isEmpty) return const SizedBox.shrink();
    final last = known.last.round();
    final change = known.length < 2
        ? 0
        : last - known[known.length - 2].round();
    final type = context.type;
    return Section(
      title: 'Results',
      child: ChartFrame(
        title: 'Class average',
        subtitle: series.length > 1
            ? 'Every exam so far'
            : '${series.first.name}, every exam so far',
        labels: [for (final e in exams) e.name],
        series: series,
        format: (v) => '${v.round()}%',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (series.length == 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    CountUp(
                      last,
                      style: type.figure,
                      format: (v) => '${v.round()}%',
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(switch (change) {
                        0 => 'the same as the exam before',
                        > 0 => 'up $change since the exam before',
                        _ => 'down ${-change} since the exam before',
                      }, style: type.small),
                    ),
                  ],
                ),
              ),
            LineChart(
              labels: [for (final e in exams) e.name],
              series: series,
              low: known.any((v) => v < 50) ? 0 : 50,
              high: 100,
              height: 150,
              format: (v) => '${v.round()}%',
              axisFormat: (v) => '${v.round()}',
            ),
          ],
        ),
      ),
    );
  }
}

/// Everyone in a class in roll order, with what matters about them today.
class ClassStudents extends StatefulWidget {
  const ClassStudents(this.students, {super.key, required this.subjectId});

  final List<Student> students;

  /// Shows marks for this subject, or none when null.
  final String? subjectId;

  @override
  State<ClassStudents> createState() => _ClassStudentsState();
}

class _ClassStudentsState extends State<ClassStudents> {
  String _query = '';

  /// Below this, reading the list is quicker than typing.
  static const _searchFrom = 12;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final exams = context.watch<ExamStore>();
    final exam = exams.published.lastOrNull;
    final paper = exam == null || widget.subjectId == null
        ? null
        : exams
              .papers(
                examId: exam.id,
                classId: widget.students.firstOrNull?.classId,
                subjectId: widget.subjectId,
              )
              .firstOrNull;
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final s in widget.students)
        if (s.name.toLowerCase().contains(query)) s,
    ];
    return Section(
      title: 'Students',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.students.length > _searchFrom)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SearchField(
                hint: 'Search ${widget.students.length} students',
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
          if (shown.isEmpty)
            EmptyState(
              title: widget.students.isEmpty
                  ? 'Nobody in this class yet'
                  : 'No student called "${_query.trim()}"',
              message: widget.students.isEmpty
                  ? 'Students appear here when the office enrols them.'
                  : 'Check the spelling, or clear the search.',
              compact: true,
            ),
          if (paper != null && shown.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                exam!.name,
                textAlign: TextAlign.end,
                style: type.caption,
              ),
            ),
          Rows(
            indent: 58,
            children: [
              for (final s in shown)
                _StudentRow(
                  s,
                  key: ValueKey(s.id),
                  mark: paper == null ? null : exams.mark(paper.id, s.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow(this.student, {super.key, required this.mark});

  final Student student;
  final double? mark;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final flags = studentFlags(context, student);
    final today = context.select((SchoolClock c) => c.today);
    final here = context.watch<AttendanceStore>().markFor(student.id, today);
    return RowTile(
      leading: Avatar(student),
      title: student.name,
      subtitleWidget: flags.isEmpty && (here == null || here == .present)
          ? null
          : Wrap(
              spacing: 10,
              children: [
                if (here != null && here != AttendanceMark.present)
                  _Fact(here.icon, '${here.label} today', here.colorIn(p)),
                for (final f in flags)
                  _Fact(f.icon, f.text, switch (f.tone) {
                    Tone.bad => p.bad,
                    Tone.live => p.sun,
                    _ => p.warn,
                  }),
              ],
            ),
      trailing: mark == null
          ? null
          : Text(Fmt.score(mark!), style: type.number),
      onTap: () => context.open(Feature.studentProfile, arg: student.id),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text, this.color);

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, fill: 1, color: color),
      const SizedBox(width: 5),
      Flexible(child: Text(text, style: context.type.small)),
    ],
  );
}
