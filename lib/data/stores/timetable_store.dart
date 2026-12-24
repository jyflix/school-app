import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// A lesson placed on a real date, with any stand-in teacher applied.
final class DayLesson {
  const DayLesson({required this.period, required this.lesson, this.cover});

  final Period period;
  final Lesson lesson;
  final Cover? cover;

  /// Who is actually teaching.
  String get teacherId => cover?.coverTeacherId ?? lesson.teacherId;
  bool get isCovered => cover?.isAssigned ?? false;
  bool get needsCover => cover != null && !cover!.isAssigned;
}

/// The bell schedule, the weekly timetable and stand-in teachers.
class TimetableStore extends SchoolStore {
  TimetableStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<Lesson> lessons,
    List<Cover> covers = const [],
  }) : _lessons = {for (final l in lessons) l.key: l},
       _covers = [...covers];

  final DirectoryStore directory;
  final InboxStore inbox;

  static const slots = 7;
  static const dayStart = 8 * 60;
  static const dayEnd = 14 * 60 + 40;

  static const bells = <Period>[
    Period(
      label: 'Assembly',
      kind: PeriodKind.assembly,
      start: 8 * 60,
      end: 8 * 60 + 20,
    ),
    Period(
      label: 'Lesson 1',
      kind: PeriodKind.lesson,
      start: 8 * 60 + 20,
      end: 9 * 60 + 5,
      slot: 1,
    ),
    Period(
      label: 'Lesson 2',
      kind: PeriodKind.lesson,
      start: 9 * 60 + 5,
      end: 9 * 60 + 50,
      slot: 2,
    ),
    Period(
      label: 'Break',
      kind: PeriodKind.recess,
      start: 9 * 60 + 50,
      end: 10 * 60 + 10,
    ),
    Period(
      label: 'Lesson 3',
      kind: PeriodKind.lesson,
      start: 10 * 60 + 10,
      end: 10 * 60 + 55,
      slot: 3,
    ),
    Period(
      label: 'Lesson 4',
      kind: PeriodKind.lesson,
      start: 10 * 60 + 55,
      end: 11 * 60 + 40,
      slot: 4,
    ),
    Period(
      label: 'Lunch',
      kind: PeriodKind.lunch,
      start: 11 * 60 + 40,
      end: 12 * 60 + 25,
    ),
    Period(
      label: 'Lesson 5',
      kind: PeriodKind.lesson,
      start: 12 * 60 + 25,
      end: 13 * 60 + 10,
      slot: 5,
    ),
    Period(
      label: 'Lesson 6',
      kind: PeriodKind.lesson,
      start: 13 * 60 + 10,
      end: 13 * 60 + 55,
      slot: 6,
    ),
    Period(
      label: 'Lesson 7',
      kind: PeriodKind.lesson,
      start: 13 * 60 + 55,
      end: 14 * 60 + 40,
      slot: 7,
    ),
  ];

  static Period periodForSlot(int slot) =>
      bells.firstWhere((p) => p.slot == slot);

  /// The bell-schedule block at a minute of the day, or null out of hours.
  static Period? periodAt(int minuteOfDay) {
    for (final p in bells) {
      if (p.contains(minuteOfDay)) return p;
    }
    return null;
  }

  Map<String, Lesson> _lessons;
  List<Cover> _covers;

  List<Cover> get covers => List.unmodifiable(_covers);

  Lesson? lesson(String classId, int weekday, int slot) =>
      _lessons['$classId-$weekday-$slot'];

  /// Weekly entries for a class or a teacher on one weekday, in slot order.
  List<Lesson> weekly({
    String? classId,
    String? teacherId,
    required int weekday,
  }) =>
      _lessons.values
          .where(
            (l) =>
                l.weekday == weekday &&
                (classId == null || l.classId == classId) &&
                (teacherId == null || l.teacherId == teacherId),
          )
          .toList()
        ..sort((a, b) => a.slot.compareTo(b.slot));

  Cover? coverFor(DateTime date, String classId, int slot) {
    for (final c in _covers) {
      if (c.slot == slot && c.classId == classId && sameDay(c.date, date)) {
        return c;
      }
    }
    return null;
  }

  /// What a class is doing on a date. Empty at weekends.
  List<DayLesson> classDay(String classId, DateTime date) => [
    for (final l in weekly(classId: classId, weekday: date.weekday))
      DayLesson(
        period: periodForSlot(l.slot),
        lesson: l,
        cover: coverFor(date, l.classId, l.slot),
      ),
  ];

  /// What a teacher is teaching on a date: their own lessons, minus any handed
  /// to someone else, plus any they are covering.
  List<DayLesson> teacherDay(String teacherId, DateTime date) {
    final own = [
      for (final l in weekly(teacherId: teacherId, weekday: date.weekday))
        if (coverFor(date, l.classId, l.slot) == null)
          DayLesson(period: periodForSlot(l.slot), lesson: l),
    ];
    final covering = [
      for (final c in _covers)
        if (c.coverTeacherId == teacherId && sameDay(c.date, date))
          if (lesson(c.classId, date.weekday, c.slot) case final Lesson l)
            DayLesson(period: periodForSlot(c.slot), lesson: l, cover: c),
    ];
    return [...own, ...covering]
      ..sort((a, b) => a.lesson.slot.compareTo(b.lesson.slot));
  }

  /// The lesson a class is in right now, if any.
  DayLesson? currentForClass(String classId) =>
      _current(classDay(classId, clock.today));

  DayLesson? currentForTeacher(String teacherId) =>
      _current(teacherDay(teacherId, clock.today));

  DayLesson? nextForClass(String classId) =>
      _next(classDay(classId, clock.today));

  DayLesson? nextForTeacher(String teacherId) =>
      _next(teacherDay(teacherId, clock.today));

  DayLesson? _current(List<DayLesson> day) =>
      day.where((l) => l.period.contains(clock.minuteOfDay)).firstOrNull;

  DayLesson? _next(List<DayLesson> day) =>
      day.where((l) => l.period.start > clock.minuteOfDay).firstOrNull;

  /// The class ids and subjects a teacher takes each week, without repeats.
  List<({String classId, String subjectId})> teachingLoad(String teacherId) => {
    for (final l in _lessons.values)
      if (l.teacherId == teacherId)
        (classId: l.classId, subjectId: l.subjectId),
  }.toList()..sort((a, b) => a.classId.compareTo(b.classId));

  /// Distinct teachers of a class, each with their subject.
  List<({String teacherId, String subjectId})> teachersOf(String classId) => {
    for (final l in _lessons.values)
      if (l.classId == classId)
        (teacherId: l.teacherId, subjectId: l.subjectId),
  }.toList()..sort((a, b) => a.subjectId.compareTo(b.subjectId));

  String? teacherFor(String classId, String subjectId) => _lessons.values
      .where((l) => l.classId == classId && l.subjectId == subjectId)
      .firstOrNull
      ?.teacherId;

  /// Teachers with nothing in a slot on a date, so they could cover it.
  List<Staff> freeTeachers(DateTime date, int slot) {
    final away = {
      for (final c in _covers)
        if (sameDay(c.date, date)) c.absentTeacherId,
    };
    return directory.teachers
        .where((t) => !away.contains(t.id))
        .where(
          (t) => teacherDay(t.id, date).every((l) => l.lesson.slot != slot),
        )
        .toList();
  }

  /// The class a teacher would be double-booked with, or null when free.
  String? clash(String teacherId, int weekday, int slot, {String? except}) =>
      _lessons.values
          .where(
            (l) =>
                l.teacherId == teacherId &&
                l.weekday == weekday &&
                l.slot == slot &&
                l.classId != except,
          )
          .firstOrNull
          ?.classId;

  // Actions ------------------------------------------------------------------

  void setLesson(Lesson lesson) {
    commit(() => _lessons = {..._lessons, lesson.key: lesson});
    _tellClass(lesson.classId, 'Timetable changed', _describe(lesson));
  }

  /// Swaps the subject, teacher and room of two slots in one class. Returns the
  /// name of a teacher who would be double-booked, or null when it worked.
  String? swap(Lesson a, Lesson b) {
    final aMoved = clash(a.teacherId, b.weekday, b.slot, except: a.classId);
    final bMoved = clash(b.teacherId, a.weekday, a.slot, except: b.classId);
    if (aMoved != null) return directory.nameOf(a.teacherId);
    if (bMoved != null) return directory.nameOf(b.teacherId);
    final newA = b.copyWith(
      subjectId: a.subjectId,
      teacherId: a.teacherId,
      room: a.room,
    );
    final newB = a.copyWith(
      subjectId: b.subjectId,
      teacherId: b.teacherId,
      room: b.room,
    );
    commit(() => _lessons = {..._lessons, newA.key: newA, newB.key: newB});
    _tellClass(
      a.classId,
      'Timetable changed',
      '${DirectoryStore.subject(a.subjectId).name} and '
          '${DirectoryStore.subject(b.subjectId).name} have swapped places.',
    );
    return null;
  }

  /// Opens a cover slot for every lesson [teacherId] will miss.
  int openCovers(String teacherId, DateTime from, DateTime to, String note) {
    final opened = <Cover>[];
    for (var d = dayOf(from); !d.isAfter(dayOf(to)); d = addDays(d, 1)) {
      for (final l in weekly(teacherId: teacherId, weekday: d.weekday)) {
        if (coverFor(d, l.classId, l.slot) != null) continue;
        opened.add(
          Cover(
            id: newId('cov'),
            date: d,
            classId: l.classId,
            slot: l.slot,
            absentTeacherId: teacherId,
            note: note,
          ),
        );
      }
    }
    if (opened.isNotEmpty) commit(() => _covers = [..._covers, ...opened]);
    return opened.length;
  }

  /// Brings cover back in line after lessons have moved: it follows the teacher
  /// who is away. Lessons they no longer have are dropped, and any that moved
  /// need someone again.
  void realignCovers() {
    bool ahead(Cover c) => !c.date.isBefore(clock.today);
    final away = {
      for (final c in _covers)
        if (ahead(c)) (c.absentTeacherId, c.date, c.note),
    };
    final kept = [
      for (final c in _covers)
        if (!ahead(c) ||
            lesson(c.classId, c.date.weekday, c.slot)?.teacherId ==
                c.absentTeacherId)
          c,
    ];
    if (kept.length != _covers.length) commit(() => _covers = kept);
    for (final (teacher, date, note) in away) {
      openCovers(teacher, date, date, note);
    }
  }

  void assignCover(String coverId, String? teacherId) {
    final cover = _covers.firstWhere((c) => c.id == coverId);
    commit(
      () => _covers = replaceWhere(
        _covers,
        (c) => c.id == coverId,
        (c) => c.assign(teacherId),
      ),
    );
    if (teacherId == null) return;
    final period = periodForSlot(cover.slot);
    inbox.notify(
      [teacherId],
      kind: AlertKind.notice,
      title: 'You are covering ${cover.classId}',
      body:
          '${period.label} for ${directory.nameOf(cover.absentTeacherId)}. '
          'Thank you.',
      link: 'timetable',
    );
  }

  void _tellClass(String classId, String title, String body) => inbox.notify(
    [
      for (final p in directory.reach(Audience(classIds: {classId})))
        if (!p.role.isStaff) p.id,
    ],
    kind: AlertKind.notice,
    title: title,
    body: body,
    link: 'timetable',
  );

  String _describe(Lesson l) =>
      '${DirectoryStore.subject(l.subjectId).name} with '
      '${directory.nameOf(l.teacherId)} is now '
      '${periodForSlot(l.slot).label.toLowerCase()} in ${l.room}.';

  @override
  String get key => 'timetable';

  @override
  Json toJson() => {
    'lessons': [for (final l in _lessons.values) l.toJson()],
    'covers': [for (final c in _covers) c.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _lessons = {
      for (final l in json.list('lessons', Lesson.fromJson)) l.key: l,
    };
    _covers = json.list('covers', Cover.fromJson);
  });
}
