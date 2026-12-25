import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/due_tag.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'lead_sheet.dart';
import 'paper_plane.dart';
import 'ringed_score.dart';

enum _Pile { todo, sent, marked }

/// A student's homework: what to do next, what is with a teacher, and what has
/// come back.
class StudentList extends StatefulWidget {
  const StudentList({super.key, this.studentId});

  /// The child that news was about.
  final String? studentId;

  @override
  State<StudentList> createState() => _StudentListState();
}

class _StudentListState extends State<StudentList> {
  _Pile _pile = _Pile.todo;
  bool _forward = true;

  void _show(_Pile pile) => setState(() {
    _forward = pile.index > _pile.index;
    _pile = pile;
  });

  @override
  Widget build(BuildContext context) => StudentScope(
    id: widget.studentId,
    title: Feature.homework.title,
    builder: _page,
  );

  Widget _page(BuildContext context, Student student) {
    final store = context.watch<HomeworkStore>();
    watchMinute(context);
    final own = context.watch<SessionStore>().role == Role.student;
    final open = store.openFor(student.id);
    final time = unbroken(Fmt.minutes(open.fold(0, (n, h) => n + h.minutes)));
    final all = store.forStudent(student.id);
    List<Homework> having(HomeworkStatus status) => [
      for (final h in all)
        if (store.statusFor(h, student.id) == status) h,
    ];
    DateTime at(Homework h, DateTime? Function(Submission s) of) =>
        of(store.submission(h.id, student.id)!)!;
    final sent = having(HomeworkStatus.submitted)
      ..sort(
        (a, b) =>
            at(b, (s) => s.submittedAt).compareTo(at(a, (s) => s.submittedAt)),
      );
    final marked = having(HomeworkStatus.returned)
      ..sort(
        (a, b) =>
            at(b, (s) => s.returnedAt).compareTo(at(a, (s) => s.returnedAt)),
      );

    return PageFrame(
      title: Feature.homework.title,
      subtitle: open.isEmpty
          ? own
                ? 'You are up to date.'
                : '${student.firstName} is up to date.'
          : own
          ? '${open.length} to do, about $time'
          : '${student.firstName} has ${open.length} to do, about $time',
      children: slideToChild(student, [
        const ChildSwitch(),
        Segments(
          options: const [
            (_Pile.todo, 'To do'),
            (_Pile.sent, 'Handed in'),
            (_Pile.marked, 'Marked'),
          ],
          value: _pile,
          onChanged: _show,
        ),
        _Sideways(
          value: _pile,
          forward: _forward,
          child: switch (_pile) {
            _Pile.todo => _ToDo(open, student: student, own: own),
            _Pile.sent => _Sent(sent, student: student),
            _Pile.marked => _Marked(marked, student: student, own: own),
          },
        ),
      ]),
    );
  }
}

/// Slides the old list out one way while the new one follows it in. The two
/// move as one strip, so that neither ever lies on top of the other.
class _Sideways extends StatelessWidget {
  const _Sideways({
    required this.value,
    required this.forward,
    required this.child,
  });

  final Object value;
  final bool forward;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.motion(Motion.slow),
    switchInCurve: Motion.enter,
    switchOutCurve: Motion.enter.flipped,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        // Only the new list counts for the height of the page.
        for (final p in previous)
          Positioned(top: 0, left: 0, right: 0, child: p),
        ?current,
      ],
    ),
    transitionBuilder: (child, animation) {
      final entering = child.key == ValueKey(value);
      final from = entering == forward ? 1.1 : -1.1;
      return SlideTransition(
        position: animation.drive(
          Tween(begin: Offset(from, 0), end: Offset.zero),
        ),
        child: FadeTransition(opacity: animation, child: child),
      );
    },
    child: KeyedSubtree(key: ValueKey(value), child: child),
  );
}

class _ToDo extends StatelessWidget {
  const _ToDo(this.open, {required this.student, required this.own});

  final List<Homework> open;
  final Student student;
  final bool own;

  @override
  Widget build(BuildContext context) {
    if (open.isEmpty) {
      return EmptyState(
        title: 'Nothing to do',
        message: own
            ? 'New homework shows up here as soon as a teacher sets it.'
            : 'New homework for ${student.firstName} shows up here as soon '
                  'as a teacher sets it.',
      );
    }
    final store = context.read<HomeworkStore>();
    final now = context.fmt.now;
    final today = dayOf(now);
    // At the weekend, "this week" is the one about to start.
    final monday = addDays(
      today,
      (isSchoolDay(today) ? 8 : 15) - today.weekday,
    );
    final [next, ...rest] = open;
    final groups = {
      'Overdue': [
        for (final h in rest)
          if (h.dueOn.isBefore(now)) h,
      ],
      'This week': [
        for (final h in rest)
          if (!h.dueOn.isBefore(now) && h.dueOn.isBefore(monday)) h,
      ],
      'Later': [
        for (final h in rest)
          if (!h.dueOn.isBefore(monday)) h,
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        NextPage(
          homework: next,
          work: store.submission(next.id, student.id),
          own: own,
          onOpen: () => openCopy(context, next, student),
        ),
        for (final MapEntry(key: title, value: items) in groups.entries)
          if (items.isNotEmpty)
            Section(
              title: title,
              child: Rows(
                indent: 58,
                children: [
                  for (final h in items)
                    RowTile(
                      leading: SubjectMark(h.subjectId),
                      title: h.title,
                      subtitle: [
                        DirectoryStore.subject(h.subjectId).name,
                        'about ${unbroken(Fmt.minutes(h.minutes))}',
                        if (store.isStarted(h.id, student.id)) 'started',
                      ].join(', '),
                      trailing: DueTag(h.dueOn),
                      onTap: () => openCopy(context, h, student),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

class _Sent extends StatelessWidget {
  const _Sent(this.sent, {required this.student});

  final List<Homework> sent;
  final Student student;

  /// Who has it, and since when it is in. While nobody teaches the class, only
  /// that it is in.
  String _where(BuildContext context, Homework h) {
    context.watch<TimetableStore>();
    final directory = context.watch<DirectoryStore>();
    final store = context.read<HomeworkStore>();
    final teacher = store.teacherOf(h);
    final sentOn = store.submission(h.id, student.id)!.submittedAt!;
    final day = context.fmt.dayInline(sentOn);
    return teacher == null
        ? 'Handed in $day'
        : 'With ${directory.nameOf(teacher)}, handed in $day';
  }

  @override
  Widget build(BuildContext context) {
    if (sent.isEmpty) {
      return const EmptyState(
        title: 'Nothing waiting',
        message: 'Work that is handed in waits here until it is marked.',
      );
    }
    return Section(
      title: 'Waiting for marks',
      top: 24,
      child: Rows(
        indent: 58,
        children: [
          for (final h in sent)
            RowTile(
              leading: SubjectMark(h.subjectId),
              title: h.title,
              subtitle: _where(context, h),
              maxSubtitleLines: 4,
              trailing: const PaperPlane(),
              onTap: () => openCopy(context, h, student),
            ),
        ],
      ),
    );
  }
}

class _Marked extends StatelessWidget {
  const _Marked(this.marked, {required this.student, required this.own});

  final List<Homework> marked;
  final Student student;
  final bool own;

  @override
  Widget build(BuildContext context) {
    if (marked.isEmpty) {
      return EmptyState(
        title: 'No marks yet',
        message: own
            ? 'Your marked work comes back here, red pen and all.'
            : 'Marked work comes back here, red pen and all.',
        moment: 1.25,
      );
    }
    final store = context.read<HomeworkStore>();
    final [newest, ...rest] = marked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        NewestMarks(
          homework: newest,
          work: store.submission(newest.id, student.id)!,
          onOpen: () => openCopy(context, newest, student),
        ),
        if (rest.isNotEmpty)
          Section(
            title: 'Before that',
            child: Rows(
              indent: 58,
              children: [
                for (final h in rest)
                  if (store.submission(h.id, student.id) case final work?)
                    RowTile(
                      leading: SubjectMark(h.subjectId),
                      title: h.title,
                      subtitle:
                          '${DirectoryStore.subject(h.subjectId).name}, '
                          '${context.fmt.dayInline(work.returnedAt!)}',
                      trailing: RingedScore(work.score ?? 0, h.points),
                      onTap: () => openCopy(context, h, student),
                    ),
              ],
            ),
          ),
      ],
    );
  }
}
