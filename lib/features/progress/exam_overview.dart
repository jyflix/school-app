import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/close_page.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';
import 'exam_form.dart';
import 'exam_path.dart';
import 'steady.dart';
import 'still_marking.dart';

/// One exam across the whole school: its days while it is coming, and how the
/// classes did once it is released.
class ExamOverview extends StatelessWidget {
  const ExamOverview(this.examId, {super.key});

  final String examId;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ExamStore>();
    final exam = store.exams.where((e) => e.id == examId).firstOrNull;
    if (exam == null) {
      return PageFrame(
        title: Feature.exams.title,
        children: const [
          EmptyState(
            title: 'Exam not found',
            message: 'It may have been removed.',
            moment: 1.25,
          ),
        ],
      );
    }
    final papers = store.papers(examId: examId);
    final classes = {for (final p in papers) p.classId}.length;
    return PageFrame(
      title: exam.name,
      subtitle:
          '${exam.span(context.fmt)}, ${Fmt.count(classes, 'class', 'classes')}',
      children: steady(context, [
        if (exam.published)
          _Averages(exam: exam, papers: papers)
        else ...[
          _Days(papers),
          _Change(exam),
        ],
      ]),
    );
  }
}

/// Moves an exam nobody has sat yet, or calls it off. Empty once the first paper
/// has begun, but still here to say so to someone who was about to do either.
class _Change extends StatelessWidget {
  const _Change(this.exam);

  final Exam exam;

  Future<void> _move(BuildContext context) async {
    final problem = await context.push<String>(
      ExamForm(moving: exam),
      name: 'move-exams',
    );
    if (problem != null && context.mounted) Toast.problem(context, problem);
  }

  Future<void> _cancel(BuildContext context) async {
    final store = context.read<ExamStore>();
    final classes = {for (final p in store.papers(examId: exam.id)) p.classId};
    final families = familiesOf([
      for (final s in context.read<DirectoryStore>().students)
        if (classes.contains(s.classId)) s,
    ]);
    final sure = await confirm(
      context,
      title: 'Cancel ${exam.name}?',
      message:
          'The papers go from the exam timetable of '
          '${Fmt.count(families, 'family', 'families')}. Those who have read '
          'about them are told.',
      action: 'Cancel this exam',
      cancel: 'Keep it',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    if (!store.isAhead(exam.id)) return Toast.problem(context, exam.tooLate);
    Toast.show(context, '${exam.name} cancelled');
    await closeThen(context, () => store.cancel(exam.id));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<ExamStore>();
    if (!context.select((SchoolClock _) => store.isAhead(exam.id))) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppButton(
            'Change the dates',
            icon: Symbols.calendar_month_rounded,
            kind: ButtonKind.soft,
            wide: true,
            onPressed: () => _move(context),
          ),
          const SizedBox(height: 22),
          AppButton(
            'Cancel this exam',
            kind: ButtonKind.danger,
            small: true,
            onPressed: () => _cancel(context),
          ),
        ],
      ),
    );
  }
}

/// The days of an exam that has not finished, as a path of flags and a list.
class _Days extends StatelessWidget {
  const _Days(this.papers);

  final List<ExamPaper> papers;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final today = context.select((SchoolClock c) => c.today);
    final days = <(DateTime, String), List<ExamPaper>>{};
    for (final p in papers) {
      days.putIfAbsent((p.startsAt, p.subjectId), () => []).add(p);
    }
    final first = dayOf(papers.first.startsAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: EdgeInsets.zero,
          color: context.colors.wash,
          child: ExamPath(
            from: first.isAfter(today) ? today : first,
            fromLabel: first.isAfter(today) ? 'Today' : 'First day',
            showSun: first.isAfter(today),
            height: 170,
            flags: [
              for (final (at, subject) in days.keys)
                (date: dayOf(at), subjectId: subject),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Rows(
          indent: 58,
          children: [
            for (final MapEntry(key: (at, subject), value: list)
                in days.entries)
              RowTile(
                leading: ExcludeSemantics(child: SubjectMark(subject)),
                title: DirectoryStore.subject(subject).name,
                subtitle:
                    '${fmt.weekday(at)}, ${fmt.time(at)}, '
                    '${Fmt.minutes(list.first.minutes)}',
                trailing: Text(
                  Fmt.count(list.length, 'class', 'classes'),
                  style: context.type.caption,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// How each class and each subject did.
class _Averages extends StatelessWidget {
  const _Averages({required this.exam, required this.papers});

  final Exam exam;
  final List<ExamPaper> papers;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final store = context.watch<ExamStore>();
    final directory = context.watch<DirectoryStore>();
    final school = store.schoolOverall(exam.id);
    final open = [
      for (final p in papers)
        if (store.needsMarks(p)) store.marking(p),
    ];
    final byClass = [
      for (final c in directory.classes)
        if (store.classOverall(c.id, exam.id) case final double average)
          (c.label, average / 100),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final bySubject = [
      for (final s in DirectoryStore.examSubjects)
        if ([
              for (final p in papers)
                if (p.subjectId == s)
                  if (store.average(p.id) case final double marks)
                    marks / p.maxMarks,
            ]
            case final shares when shares.isNotEmpty)
          (
            DirectoryStore.subject(s).name,
            shares.reduce((a, b) => a + b) / shares.length,
          ),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (school == null)
          const EmptyState(
            title: 'No marks yet',
            message: 'The averages show up here as marks come in.',
            compact: true,
          )
        else
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountUp(
                  school,
                  format: (v) => '${v.round()}%',
                  style: type.figure.copyWith(fontSize: 60),
                ),
                const SizedBox(height: 2),
                Text('average across the school', style: type.body),
              ],
            ),
          ),
        if (open.isNotEmpty)
          Section(
            title: 'Still marking',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${Fmt.count(open.length, 'paper')} '
                  '${open.length == 1 ? 'has' : 'have'} marks missing, so the '
                  'averages can still change. A family is told when a mark of '
                  'theirs comes in.',
                  style: type.small,
                ),
                const SizedBox(height: 6),
                StillMarking(open),
              ],
            ),
          ),
        if (school != null) ...[
          Section(
            title: 'By class',
            child: RankedBars(items: byClass, max: 1, format: Fmt.percent),
          ),
          Section(
            title: 'By subject',
            child: RankedBars(items: bySubject, max: 1, format: Fmt.percent),
          ),
        ],
      ],
    );
  }
}
