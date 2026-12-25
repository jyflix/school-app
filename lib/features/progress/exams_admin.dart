import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'exam_facts.dart';
import 'exam_form.dart';
import 'exam_overview.dart';
import 'marking_board.dart';
import 'steady.dart';
import 'still_marking.dart';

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
                    subtitle: [
                      e.exam.span(context.fmt),
                      if (e.papers
                              .where((m) => store.needsMarks(m.paper))
                              .length
                          case final open when open > 0)
                        '${Fmt.count(open, 'paper')} still to be marked',
                    ].join(', '),
                    maxSubtitleLines: 3,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (store.schoolOverall(e.exam.id)
                            case final double average) ...[
                          Text(
                            '${average.round()}%',
                            style: context.type.number,
                          ),
                          const SizedBox(width: 6),
                        ],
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
    context.watch<DirectoryStore>();
    final store = context.watch<ExamStore>();
    final done = papers.where((m) => m.complete).length;
    final open = papers.where((m) => store.needsMarks(m.paper)).toList();
    final families = familiesOf(store.reported(exam.id));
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
          ],
          // Whoever still has marks to enter can be asked after the release
          // too.
          if (open.isNotEmpty) ...[
            Text('Still marking', style: type.heading),
            const SizedBox(height: 4),
            StillMarking(open),
            const SizedBox(height: 16),
          ] else if (!exam.published) ...[
            const Note(
              'Every mark is in.',
              icon: Symbols.check_circle_rounded,
              tone: Tone.good,
            ),
            const SizedBox(height: 16),
          ],
          if (exam.published)
            AppButton(
              // Its own button, not the one below in another shape.
              key: const ValueKey('results'),
              'See the results',
              kind: ButtonKind.soft,
              onPressed: () => _AdminExamsState._open(context, exam),
            )
          else
            AppButton(
              'Release results',
              icon: Symbols.send_rounded,
              wide: true,
              kind: open.isEmpty ? ButtonKind.primary : ButtonKind.soft,
              onPressed: onRelease,
            ),
        ],
      ),
    );
  }
}
