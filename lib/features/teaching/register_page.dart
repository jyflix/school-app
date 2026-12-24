import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';
import 'register_bar.dart';
import 'register_room.dart';
import 'register_sheet.dart';
import 'register_stage.dart';

/// Taking the register. The page is the room: tap an empty seat, tick the rest.
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.classId});

  /// The class to open. Defaults to the one that is waiting.
  final String? classId;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

/// A class and a day.
typedef _Key = (String classId, String day);

class _RegisterPageState extends State<RegisterPage>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _stage = GlobalKey();

  late final _wave = AnimationController(vsync: this)
    ..addListener(_feelRows)
    ..addStatusListener((s) {
      if (s.isCompleted) setState(() => _rippling = const {});
    });
  Set<String> _rippling = const {};
  int _rows = 1;
  int _rowsFelt = 0;

  late String? _classId = widget.classId ?? _waitingClass();
  DateTime? _date;

  /// Seats or rows, once someone has chosen. Null follows the text size.
  bool? _asList;

  /// Kept per class and day, so looking at another class loses nothing.
  final _drafts = <_Key, RegisterDraft>{};

  /// Whose families each save during this visit told.
  final _told = <_Key, List<Student>>{};

  String? _waitingClass() {
    final timetable = context.read<TimetableStore>();
    final directory = context.read<DirectoryStore>();
    final attendance = context.read<AttendanceStore>();
    final me = context.read<SessionStore>().me.id;
    return registerDue(timetable, attendance, directory, me) ??
        timetable.currentForTeacher(me)?.lesson.classId ??
        teacherClasses(timetable, directory, me).firstOrNull?.schoolClass.id;
  }

  double get _roomWidth =>
      MediaQuery.widthOf(context) - PageFrame.margin(context) * 2;

  bool get _listed =>
      _asList ??
      !RegisterRoom.fits(_roomWidth, MediaQuery.textScalerOf(context).scale(1));

  @override
  void dispose() {
    _wave.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final schoolClass = directory.classes
        .where((c) => c.id == _classId)
        .firstOrNull;
    if (schoolClass == null) return _nothing(context);

    final attendance = context.watch<AttendanceStore>();
    final timetable = context.watch<TimetableStore>();
    final today = context.select((SchoolClock c) => c.today);
    final me = context.watch<SessionStore>().me;

    // At a weekend, the week just gone is the one worth looking at.
    var lastDay = today;
    while (!isSchoolDay(lastDay)) {
      lastDay = addDays(lastDay, -1);
    }
    final date = _date ?? lastDay;
    final key = (schoolClass.id, dayKey(date));
    final asking = [
      for (final r in context.watch<LeaveStore>().pendingFor(me.id))
        if (r.covers(date) &&
            directory.studentsIn(schoolClass.id).any((s) => s.id == r.personId))
          r,
    ];
    final sheet = RegisterSheet(
      schoolClass: schoolClass,
      date: date,
      students: directory.studentsIn(schoolClass.id),
      saved: attendance.register(schoolClass.id, date),
      suggested: attendance.suggested(schoolClass.id, date),
      draft: _drafts[key],
      arrivals: _arrivals(attendance, date),
      notes: _notes(context.watch<FrontDeskStore>(), asking, date),
    );
    final canTake = !date.isAfter(today);
    final classes = {
      for (final c in teacherClasses(timetable, directory, me.id))
        c.schoolClass.id,
      schoolClass.id,
    };
    final justSaved = sheet.isChanged ? null : _told[key];
    final told =
        justSaved ?? attendance.toTell(schoolClass.id, date, sheet.marks);
    final now = timetable.currentForTeacher(me.id)?.lesson;

    return PopScope(
      canPop: _drafts.values.every((d) => d.isEmpty),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) unawaited(_askToLeave());
      },
      child: PageFrame(
        title: 'Register',
        controller: _scroll,
        actions: [
          if (canTake)
            RoundButton(
              icon: _listed
                  ? Symbols.event_seat_rounded
                  : Symbols.view_list_rounded,
              label: _listed ? 'Show the seats' : 'Show as a list',
              onTap: () => setState(() => _asList = !_listed),
            ),
        ],
        bottom: canTake
            ? RegisterBar(
                marks: sheet.marks,
                told: told,
                names: firstNames(sheet.students),
                justSaved: justSaved != null,
                action: sheet.isTaken ? 'Save correction' : 'Save register',
                onSave: !sheet.isTaken || sheet.isChanged
                    ? () => _save(key, sheet, told, me.id)
                    : null,
              )
            : null,
        slivers: [
          SliverToBoxAdapter(
            child: canTake
                ? RegisterStage(
                    key: _stage,
                    sheet: sheet,
                    room: now?.classId == schoolClass.id && sameDay(date, today)
                        ? now!.room
                        : schoolClass.room,
                    takenBy: switch (sheet.saved?.takenBy) {
                      null => null,
                      final by when by == me.id => 'you',
                      final by => directory.nameOf(by),
                    },
                    listed: _listed,
                    wave: _wave,
                    rippling: _rippling,
                    onMark: (s, mark) => _mark(key, sheet, s, mark),
                    onChoose: (s) => _choose(key, sheet, s),
                    onEveryone: () => _everyone(key, sheet),
                  )
                : Padding(
                    padding: const EdgeInsets.all(Layout.margin),
                    child: EmptyState(
                      title: '${context.fmt.weekday(date)} is still to come',
                      message: 'You can take this register on the day.',
                      moment: .06,
                    ),
                  ),
          ),
          PageFrame.gutter(
            context,
            sliver: SliverToBoxAdapter(
              child: Section(
                title: isSchoolDay(today) ? 'This week' : 'Last week',
                child: DayStrip(
                  days: schoolWeek(lastDay),
                  value: date,
                  marked: (d) => attendance.register(schoolClass.id, d) != null,
                  onChanged: (d) {
                    setState(() => _date = d);
                    _toTop();
                  },
                ),
              ),
            ),
          ),
        ],
        children: [
          for (final r in asking)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Note(
                '${directory.nameOf(r.requestedBy)} asked for time off for '
                '${directory.person(r.personId).firstName}, and '
                '${sameDay(date, today) ? 'today' : 'this day'} is part of it.',
                icon: Feature.approvals.icon,
                action: 'Answer',
                onAction: () => context.open(Feature.approvals, arg: r.id),
              ),
            ),
          if (classes.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Choices(
                wrap: true,
                options: [for (final c in classes) (c, c)],
                icons: {
                  for (final c in classes)
                    if (attendance.register(c, date) != null)
                      c: Symbols.check_rounded,
                },
                value: schoolClass.id,
                onChanged: (c) => setState(() => _classId = c),
              ),
            ),
        ],
      ),
    );
  }

  /// `9:02` of `9:02 am`, which is all a seat has room for.
  String _short(DateTime at) => context.fmt.time(at).split(' ').first;

  Map<String, SeatNote> _arrivals(AttendanceStore attendance, DateTime date) =>
      {
        for (final l in attendance.latesOn(date))
          l.studentId: (
            short: 'Late ${_short(l.at)}',
            full: 'in at ${context.fmt.time(l.at)}',
            gone: false,
          ),
      };

  /// What the front desk and the families have said about a day. Everyone who
  /// takes this register may see where a student is.
  Map<String, SeatNote> _notes(
    FrontDeskStore desk,
    List<LeaveRequest> asking,
    DateTime date,
  ) => {
    for (final r in asking)
      r.personId: (short: 'Asked off', full: 'time off asked for', gone: false),
    // They come newest first, and the newest visit is the one that counts.
    for (final v in {
      for (final v in desk.healthVisits().reversed)
        if (sameDay(v.at, date)) v.studentId: v,
    }.values)
      v.studentId: ?switch (v.outcome) {
        CareOutcome.resting => (
          short: 'Sick bay',
          full: 'in the sick bay',
          gone: true,
        ),
        CareOutcome.sentHome => (
          short: 'Sent home',
          full: 'sent home',
          gone: true,
        ),
        CareOutcome.backToClass => null,
      },
    for (final x in desk.passes())
      if (x.usedAt case final at? when sameDay(at, date))
        x.studentId: (
          short: 'Left ${_short(at)}',
          full: 'left at ${context.fmt.time(at)}',
          gone: true,
        ),
  };

  Widget _nothing(BuildContext context) => PageFrame(
    title: 'Register',
    children: [
      _classId == null
          ? const EmptyState(
              title: 'No classes yet',
              message: 'Your classes appear once they are on your timetable.',
              moment: 1.25,
            )
          : EmptyState(
              title: 'That class is not here',
              message: 'It may have a new name.',
              action: 'Show my classes',
              onAction: () => setState(() => _classId = _waitingClass()),
              moment: 1.25,
            ),
    ],
  );

  // Marking ------------------------------------------------------------------

  void _mark(_Key key, RegisterSheet sheet, Student s, AttendanceMark mark) {
    setState(() {
      final draft = _drafts[key] ??= RegisterDraft();
      // Back to what is already saved is not a change.
      if (sheet.saved?.marks[s.id] == mark) {
        draft.marks.remove(s.id);
      } else {
        draft.marks[s.id] = mark;
      }
    });
  }

  Future<void> _choose(_Key key, RegisterSheet sheet, Student s) async {
    Haptic.tick(context);
    final mark = await pickOne<AttendanceMark>(
      context,
      title: s.name,
      options: AttendanceMark.values,
      selected: sheet.marks[s.id],
      label: (m) => m.label,
      detail: (m) => switch (m) {
        AttendanceMark.present => 'Here for the start',
        AttendanceMark.late => 'Came in after the start',
        AttendanceMark.absent => 'Not here, and nobody has said why',
        AttendanceMark.excused => 'Not here, with permission',
      },
      leading: (m) =>
          Icon(m.icon, size: 28, fill: 1, color: m.colorIn(context.colors)),
    );
    if (mark != null && mounted) _mark(key, sheet, s, mark);
  }

  void _everyone(_Key key, RegisterSheet sheet) {
    final waiting = sheet.waiting;
    setState(() {
      (_drafts[key] ??= RegisterDraft()).ticked.addAll(waiting);
      _ripple(waiting, sheet.students.length);
    });
    _follow();
  }

  void _save(_Key key, RegisterSheet sheet, List<Student> told, String me) {
    final attendance = context.read<AttendanceStore>();
    (sheet.isTaken ? attendance.correct : attendance.take)(
      classId: sheet.schoolClass.id,
      date: sheet.date,
      marks: sheet.marks,
      by: me,
    );
    // The first time, the stamp on the board makes its own thump.
    if (sheet.isTaken) Haptic.success(context);
    setState(() {
      _drafts.remove(key);
      _told[key] = told;
      if (!sheet.isTaken) _ripple(sheet.waiting, sheet.students.length);
    });
    if (!sheet.isTaken) _toTop();
  }

  Future<void> _askToLeave() async {
    final leave = await confirm(
      context,
      title: 'Leave without saving?',
      message: 'This register has marks that are not saved yet.',
      action: 'Leave',
      cancel: 'Stay',
    );
    if (leave && mounted) Navigator.pop(context);
  }

  // Moving -------------------------------------------------------------------

  /// Runs the wave through these students' seats.
  void _ripple(Set<String> ids, int students) {
    if (ids.isEmpty || context.calm || _listed) return;
    _rows = RegisterRoom.rows(students, _roomWidth);
    _rowsFelt = 0;
    _rippling = ids;
    _wave
      ..duration = SeatWave.duration(_rows)
      ..forward(from: 0);
  }

  /// A small tick in the hand as the wave reaches each row.
  void _feelRows() {
    final row = (SeatWave.crest(_wave.value, 0) * _rows).floor();
    if (row <= _rowsFelt || row > _rows) return;
    _rowsFelt = row;
    Haptic.tick(context);
  }

  /// Follows the wave down, so the back row is on screen when it lands.
  void _follow() {
    final box = _stage.currentContext?.findRenderObject();
    if (box == null || !_wave.isAnimating) return;
    final back = RenderAbstractViewport.of(box).getOffsetToReveal(box, 1);
    if (back.offset <= _scroll.offset) return;
    unawaited(
      _scroll.animateTo(
        back.offset.clamp(0, _scroll.position.maxScrollExtent),
        duration: _wave.duration! * .8,
        curve: Curves.easeInOut,
      ),
    );
  }

  void _toTop() {
    if (!_scroll.hasClients || _scroll.offset == 0) return;
    if (context.calm) return _scroll.jumpTo(0);
    unawaited(_scroll.animateTo(0, duration: Motion.slow, curve: Motion.move));
  }
}
