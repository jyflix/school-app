import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'ask_row.dart';
import 'exam_facts.dart';
import 'exam_form.dart';
import 'exam_overview.dart';
import 'marking_board.dart';
import 'steady.dart';

/// Every exam in the school: what can be released, what is coming, and what is
/// already out.
class AdminExams extends StatefulWidget {
  const AdminExams({super.key});

  @override
  State<AdminExams> createState() => _AdminExamsState();
}

class _AdminExamsState extends State<AdminExams> {
  /// Released while this page is open. They keep their place, stamped, so the
  /// result shows where the button was.
  final _fresh = <String>{};

  Future<void> _release(Exam exam, List<Marking> papers) async {
    final store = context.read<ExamStore>();
    final families = familiesOf(store.reported(exam.id));
    final short = papers.where((m) => !m.complete).length;
    final sure = await confirm(
      context,
      title: 'Release ${exam.name}?',
      message: [
        '${Fmt.count(families, 'family', 'families')} will be told, and can '
            'open the report card straight away.',
        if (short > 0)
          '${Fmt.count(short, 'paper')} still '
              '${short == 1 ? 'has' : 'have'} marks missing. A subject stays '
              'off a student\u2019s report until their mark is in.',
      ].join(' '),
      action: 'Release results',
    );
    if (!sure || !mounted) return;
    setState(() => _fresh.add(exam.id));
    store.publish(exam.id);
  }

  Future<void> _schedule() async {
    final told = await context.push<String>(
      const ExamForm(),
      name: 'schedule-exams',
    );
    if (told != null && mounted) Toast.show(context, told);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ExamStore>();
    final today = context.select((SchoolClock c) => c.today);
    final exams = [
      for (final e in store.exams)
        (
          exam: e,
          papers: [
            for (final p in store.papers(examId: e.id)) store.marking(p),
          ],
        ),
    ];
    final ready = [
      for (final e in exams)
        if (_fresh.contains(e.exam.id) ||
            !e.exam.published && e.exam.isOver(today))
          e,
    ];
    final coming = [
      for (final e in exams)
        if (!e.exam.published && !e.exam.isOver(today)) e,
    ];
    final released = [
      for (final e in exams.reversed)
        if (e.exam.published && !_fresh.contains(e.exam.id)) e,
    ];
    return PageFrame(
      title: Feature.exams.title,
      bottom: AppButton(
        'Schedule exams',
        icon: Symbols.add_rounded,
        wide: true,
        onPressed: _schedule,
      ),
      children: steady(context, [
        for (final (i, e) in ready.indexed)
          _Ready(
            key: ValueKey(e.exam.id),
            exam: e.exam,
            papers: e.papers,
            top: i == 0 ? 0 : 34,
            onRelease: () => _release(e.exam, e.papers),
          ),
        Section(
          title: 'Coming up',
          child: coming.isEmpty
              ? Text('No exams are scheduled.', style: context.type.small)
              : Rows(
                  children: [
                    for (final e in coming)
                      Reveal(
                        key: ValueKey(e.exam.id),
                        child: RowTile(
                          title: e.exam.name,
                          subtitle:
                              '${e.exam.span(context.fmt)}, '
                              '${Fmt.count(e.papers.length, 'paper')}',
                          trailing: Tag(
                            switch (daysBetween(today, e.exam.startsOn)) {
                              < 1 => 'Now',
                              1 => 'Tomorrow',
                              final n => 'In $n days',
                            },
                            tone: e.exam.startsOn.isAfter(today)
                                ? Tone.accent
                                : Tone.live,
                          ),
                          onTap: () => _open(context, e.exam),
                        ),
                      ),
                  ],
                ),
        ),
        if (released.isNotEmpty)
          Section(
            title: 'Released',
            child: Rows(
              children: [
                for (final e in released)
                  RowTile(
                    title: e.exam.name,
                    subtitle: e.exam.span(context.fmt),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_average(store, e.papers).round()}%',
                          style: context.type.number,
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Symbols.chevron_right_rounded,
                          size: 22,
                          color: context.colors.inkFaint,
                        ),
                      ],
                    ),
                    onTap: () => _open(context, e.exam),
                  ),
              ],
            ),
          ),
      ]),
    );
  }

  static double _average(ExamStore store, List<Marking> papers) {
    final classes = {for (final m in papers) m.paper.classId};
    return classes.fold(
          0.0,
          (sum, c) => sum + store.classOverall(c, papers.first.paper.examId),
        ) /
        classes.length;
  }

  static void _open(BuildContext context, Exam exam) =>
      context.push<void>(ExamOverview(exam.id), name: Feature.exams.name);
}

/// An exam everyone has sat: how much is marked, who is still marking, and the
/// button that sends the results home.
class _Ready extends StatelessWidget {
  const _Ready({
    super.key,
    required this.exam,
    required this.papers,
    required this.top,
    required this.onRelease,
  });

  final Exam exam;
  final List<Marking> papers;
  final double top;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final done = papers.where((m) => m.complete).length;
    context.watch<DirectoryStore>();
    final families = familiesOf(context.watch<ExamStore>().reported(exam.id));
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(exam.name, style: type.title),
          const SizedBox(height: 2),
          Text('${exam.span(context.fmt)}, every paper sat', style: type.small),
          const SizedBox(height: 14),
          MergeSemantics(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              children: [
                CountUp(done, style: type.figure.copyWith(fontSize: 54)),
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    'of ${papers.length} papers marked',
                    style: type.body,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Stack(
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                opacity: exam.published ? .3 : 1,
                duration: context.motion(Motion.slow),
                child: MarkingBoard(papers),
              ),
              if (exam.published)
                Stamp(
                  'RELEASED',
                  detail: context.fmt.shortDate(context.fmt.now).toUpperCase(),
                  size: 38,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (exam.published) ...[
            Text(
              '${Fmt.count(families, 'family', 'families')} told. The report '
              'card is ready for them to open.',
              style: type.body,
            ),
            const SizedBox(height: 14),
            AppButton(
              // Its own button, not the one below in another shape.
              key: const ValueKey('results'),
              'See the results',
              kind: ButtonKind.soft,
              onPressed: () => _AdminExamsState._open(context, exam),
            ),
          ] else ...[
            _StillMarking(papers.where((m) => !m.complete).toList()),
            const SizedBox(height: 16),
            AppButton(
              'Release results',
              icon: Symbols.send_rounded,
              wide: true,
              kind: done == papers.length
                  ? ButtonKind.primary
                  : ButtonKind.soft,
              onPressed: onRelease,
            ),
          ],
        ],
      ),
    );
  }
}

/// Teachers with marks still to enter, and a way to ask each of them.
class _StillMarking extends StatefulWidget {
  const _StillMarking(this.papers);

  final List<Marking> papers;

  @override
  State<_StillMarking> createState() => _StillMarkingState();
}

class _StillMarkingState extends State<_StillMarking> {
  static const _few = 3;
  bool _all = false;

  /// `Science for 5A, 5B and 6A`, and the same for any other subject.
  static String _bySubject(List<Marking> papers) {
    final classes = <String, List<String>>{};
    for (final m in papers) {
      classes
          .putIfAbsent(DirectoryStore.subject(m.paper.subjectId).name, () => [])
          .add(m.paper.classId);
    }
    return [
      for (final MapEntry(key: name, value: ids) in classes.entries)
        '$name for ${Fmt.list(ids..sort())}',
    ].join('. ');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.papers.isEmpty) {
      return const Note(
        'Every mark is in.',
        icon: Symbols.check_circle_rounded,
        tone: Tone.good,
      );
    }
    final timetable = context.watch<TimetableStore>();
    final directory = context.watch<DirectoryStore>();
    final left = <String?, List<Marking>>{};
    for (final m in widget.papers) {
      final teacher = timetable.teacherFor(m.paper.classId, m.paper.subjectId);
      left.putIfAbsent(teacher, () => []).add(m);
    }
    final teachers = left.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Still marking', style: context.type.heading),
        const SizedBox(height: 4),
        Rows(
          indent: 58,
          children: [
            for (final MapEntry(key: id, value: papers)
                in _all ? teachers : teachers.take(_few))
              if (directory.find(id) case final gone? when !gone.active)
                RowTile(
                  leading: Avatar(gone),
                  title: '${gone.displayName} has left',
                  subtitle:
                      '${_bySubject(papers)}. Give the lessons to someone else.',
                  maxSubtitleLines: 4,
                  onTap: () => context.open(Feature.timetable, arg: gone.id),
                )
              else
                AskRow(
                  person: directory.find(id),
                  title: directory.find(id)?.displayName ?? 'No teacher',
                  subtitle: _bySubject(papers),
                ),
          ],
        ),
        if (teachers.length > _few)
          AppButton(
            _all ? 'Show fewer' : 'Show all ${teachers.length} teachers',
            small: true,
            kind: ButtonKind.plain,
            onPressed: () => setState(() => _all = !_all),
          ),
      ],
    );
  }
}
