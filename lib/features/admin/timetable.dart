import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'chart_plan.dart';
import 'edit_bar.dart';
import 'lesson_editor.dart';
import 'lesson_sheet.dart';
import 'timetable_chart.dart';
import 'week_owner.dart';

/// The week's lessons, for whoever is signed in. The principal can look at any
/// class or teacher, and change what they see.
class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key, this.arg});

  /// A class or teacher to open on. Only the principal and staff can choose.
  final String? arg;

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  late ChartView _view =
      context.read<SessionStore>().role == Role.admin ||
          MediaQuery.widthOf(context) >= 600
      ? ChartView.week
      : ChartView.day;
  DateTime? _day;
  WeekOwner? _chosen;

  bool _editing = false;
  ChartLesson? _picked;
  EditNote _note = EditNote.hint;

  /// The two lessons that changed places last, for Undo.
  (Lesson, Lesson)? _swapped;

  /// Null when there is nobody to show.
  WeekOwner? _owner(SessionStore session, DirectoryStore directory) {
    final me = session.me;
    if (session.role.isStaff) {
      if (_chosen case final chosen?) return chosen;
      if (widget.arg != null) return WeekOwner.find(directory, widget.arg);
      return session.role == Role.admin
          ? WeekOwner.ofClass(directory.classes.first.id)
          : WeekOwner.ofTeacher(me.id);
    }
    if (me is Guardian && directory.childrenOf(me.id).isEmpty) return null;
    return WeekOwner.ofClass(session.focusStudent.classId);
  }

  // Changing the timetable ---------------------------------------------------

  void _startEditing() => setState(() {
    _editing = true;
    _view = ChartView.week;
    _picked = null;
    _swapped = null;
    _note = EditNote.hint;
  });

  void _stopEditing() => setState(() {
    _editing = false;
    _picked = null;
  });

  void _say(EditNote note) => setState(() {
    _note = note;
    _swapped = null;
  });

  Lesson? _lessonAt(Lesson lesson, Spot to) => context
      .read<TimetableStore>()
      .lesson(lesson.classId, to.column + 1, to.slot);

  /// Why a lesson and whatever its class has at [to] cannot change places.
  String? _refusal(ChartLesson from, Spot to) {
    final timetable = context.read<TimetableStore>();
    final directory = context.read<DirectoryStore>();
    final a = from.lesson;
    final b = _lessonAt(a, to);
    if (b == null) return 'Grade ${a.classId} has no lesson then.';
    for (final (who, there) in [(a, b), (b, a)]) {
      final busy = timetable.clash(
        who.teacherId,
        there.weekday,
        there.slot,
        except: who.classId,
      );
      if (busy != null) {
        return '${directory.nameOf(who.teacherId)} teaches $busy on '
            '${weekdayName(there.weekday)}, lesson ${there.slot}.';
      }
    }
    return null;
  }

  bool _move(ChartLesson from, Spot to) {
    final timetable = context.read<TimetableStore>();
    final a = from.lesson;
    final b = _lessonAt(a, to);
    final reason = _refusal(from, to);
    if (reason != null || b == null) {
      _say(EditNote.refused(reason ?? 'There is nothing to swap with.'));
      return false;
    }
    final busy = timetable.swap(a, b);
    if (busy != null) {
      _say(EditNote.refused('$busy is already teaching then.'));
      return false;
    }
    timetable.realignCovers();
    setState(() {
      _picked = null;
      _swapped = (a, b);
      _note = EditNote.done(
        '${DirectoryStore.subject(a.subjectId).name} and '
        '${DirectoryStore.subject(b.subjectId).name} have changed places.',
      );
    });
    return true;
  }

  void _undo() {
    final (a, b) = _swapped!;
    final timetable = context.read<TimetableStore>();
    final nowA = timetable.lesson(a.classId, a.weekday, a.slot)!;
    final nowB = timetable.lesson(b.classId, b.weekday, b.slot)!;
    timetable
      ..swap(nowA, nowB)
      ..realignCovers();
    _say(const EditNote.done('Put back as it was.'));
  }

  void _hover(ChartLesson? from, Spot? over) {
    if (from == null || over == null || over == from.spot) {
      return _say(EditNote.hint);
    }
    final reason = _refusal(from, over);
    final there = _lessonAt(from.lesson, over);
    _say(
      reason != null
          ? EditNote.refused(reason)
          : EditNote.ready(
              'Let go to swap with '
              '${DirectoryStore.subject(there!.subjectId).name}.',
            ),
    );
  }

  Future<void> _tap(ChartLesson lesson) async {
    if (_editing) return _edit(lesson);
    final date = schoolWeek(context.read<SchoolClock>().today)[lesson.column];
    final change = await showLessonSheet(context, lesson.day, date);
    if (!change || !mounted) return;
    _startEditing();
    await _edit(lesson);
  }

  Future<void> _edit(ChartLesson lesson) async {
    final result = await showLessonEditor(context, lesson.lesson);
    if (!mounted) return;
    switch (result) {
      case LessonSaved(lesson: final l):
        _say(
          EditNote.done(
            '${weekdayName(l.weekday)}, lesson ${l.slot} is now '
            '${DirectoryStore.subject(l.subjectId).name} with '
            '${context.read<DirectoryStore>().nameOf(l.teacherId)}.',
          ),
        );
      case LessonSwap():
        setState(() {
          _picked = lesson;
          _swapped = null;
          _note = EditNote.ready(
            'Tap the lesson to swap with '
            '${DirectoryStore.subject(lesson.lesson.subjectId).name}. Faded '
            'ones would clash.',
          );
        });
      case null:
        break;
    }
  }

  // Drawing ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final timetable = context.watch<TimetableStore>();
    final today = context.select((SchoolClock c) => c.today);
    final admin = session.role == Role.admin;
    final owner = _owner(session, directory);
    if (owner == null) return _nobody(session, directory);

    final days = schoolWeek(today);
    final day =
        days.where((d) => d == _day).firstOrNull ??
        days.where((d) => d == today).firstOrNull ??
        days.first;
    List<DayLesson> lessonsOn(DateTime d) {
      // Changes are made to the normal week, without this week's cover.
      if (_editing) {
        return [
          for (final l in timetable.weekly(
            classId: owner.isClass ? owner.id : null,
            teacherId: owner.isClass ? null : owner.id,
            weekday: d.weekday,
          ))
            DayLesson(period: TimetableStore.periodForSlot(l.slot), lesson: l),
        ];
      }
      return owner.isClass
          ? timetable.classDay(owner.id, d)
          : timetable.teacherDay(owner.id, d);
    }

    return PageFrame(
      title: _editing ? 'Change lessons' : 'Timetable',
      subtitle: admin ? null : _subtitle(owner, session, directory, timetable),
      actions: [
        if (admin && !_editing)
          RoundButton(
            icon: Symbols.edit_rounded,
            label: 'Change the timetable',
            onTap: _startEditing,
          ),
      ],
      bottom: _editing
          ? EditBar(
              note: _note,
              onDone: _stopEditing,
              action: _picked != null
                  ? 'Cancel'
                  : _swapped != null
                  ? 'Undo'
                  : null,
              onAction: _picked != null
                  ? () => setState(() {
                      _picked = null;
                      _note = EditNote.hint;
                    })
                  : _undo,
            )
          : null,
      children: [
        const ChildSwitch(),
        if (admin)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: WeekChooser(
              value: owner,
              onChanged: (o) => setState(() {
                _chosen = o;
                _picked = null;
                _swapped = null;
                _note = EditNote.hint;
              }),
            ),
          ),
        Unfold(
          open: !_editing,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Segments(
              options: const [(ChartView.day, 'Day'), (ChartView.week, 'Week')],
              value: _view,
              onChanged: (v) => setState(() => _view = v),
            ),
          ),
        ),
        TimetableChart(
          days: days,
          day: day,
          lessonsOn: lessonsOn,
          view: _view,
          byClass: !owner.isClass,
          above: admin ? 440 : 400,
          onView: (v) => setState(() => _view = v),
          onDay: (d) => setState(() => _day = d),
          onTap: _tap,
          picked: _picked,
          refusal: _editing ? _refusal : null,
          onMove: _editing ? _move : null,
          onHover: _hover,
        ),
        if (!_editing)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Swap(
              value: _view,
              child: Text(
                _view == ChartView.week
                    ? 'Tap a day to open it, or pinch the chart.'
                    : 'Swipe for the next day. Pinch to see the week.',
                style: context.type.caption,
              ),
            ),
          ),
      ],
    );
  }

  String _subtitle(
    WeekOwner owner,
    SessionStore session,
    DirectoryStore directory,
    TimetableStore timetable,
  ) {
    if (owner.isClass) return owner.name(directory);
    final count = Fmt.count(
      lessonsAWeek(timetable, owner.id),
      'lesson a week',
      'lessons a week',
    );
    return owner.id == session.me.id
        ? count
        : '${owner.name(directory)}, $count';
  }

  Widget _nobody(SessionStore session, DirectoryStore directory) => PageFrame(
    title: 'Timetable',
    children: [
      if (session.role.isStaff)
        EmptyState(
          title: 'No timetable for that',
          message: 'The class or teacher this link points to is not here.',
          moment: 1.25,
          action: session.role == Role.admin ? 'Choose a class' : 'See my own',
          onAction: () => setState(
            () => _chosen = session.role == Role.admin
                ? WeekOwner.ofClass(directory.classes.first.id)
                : WeekOwner.ofTeacher(session.me.id),
          ),
        )
      else
        const EmptyState(
          title: 'No children yet',
          message:
              'Lessons show up here once the school has linked a child to '
              'your account.',
          moment: 1.25,
        ),
    ],
  );
}
