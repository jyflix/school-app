import '../models/models.dart';
import 'cover_news.dart';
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

/// Days a teacher has off.
typedef Absence = ({String teacherId, DateTime from, DateTime to, String note});

/// Why two lessons of a class cannot change places: the teacher or the room
/// [lesson] needs is with [classId] at the time [there] is.
typedef SwapClash = ({Lesson lesson, Lesson there, bool room, String classId});

/// The bell schedule, the weekly timetable and stand-in teachers.
class TimetableStore extends SchoolStore with CoverNews {
  TimetableStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<Lesson> lessons,
    List<Cover> covers = const [],
  }) : _lessons = {for (final l in lessons) l.key: l},
       _covers = [...covers] {
    directory.addListener(realignCovers);
  }

  @override
  final DirectoryStore directory;
  @override
  final InboxStore inbox;

  /// Who has time off. [LeaveStore] knows, and says so here.
  Iterable<Absence> Function() absences = () => const [];

  /// Called when who is in, or who teaches what, may have changed. A follower
  /// may send news: unlike a listener, it does not hear when the timetable is
  /// read from the device, long after the news went out.
  final followers = <void Function()>[];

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

  /// The last swap, for as long as the timetable is just as it left it.
  _Swap? _lastSwap;

  /// Every lesson with a stand-in or in need of one. Nobody has to open cover
  /// for a teacher who has left: until their lessons are given to someone else,
  /// those of this week, or of the next once this one is over, are here.
  @override
  List<Cover> get covers {
    final today = clock.today;
    final last = schoolWeek(nextSchoolDay(today)).last;
    final left = lessonsLeftBehind;
    return [
      ..._covers,
      if (left.isNotEmpty)
        for (var d = today; !d.isAfter(last); d = addDays(d, 1))
          for (final l in left)
            if (l.weekday == d.weekday && _stored(d, l.classId, l.slot) == null)
              ?_leftOpen(l, d),
    ];
  }

  /// Lessons still in the name of someone who has left, in the order of the
  /// week.
  List<Lesson> get lessonsLeftBehind =>
      _lessons.values.where((l) => _hasLeft(l.teacherId)).toList()..sort(
        (a, b) => a.weekday != b.weekday
            ? a.weekday - b.weekday
            : a.slot != b.slot
            ? a.slot - b.slot
            : a.classId.compareTo(b.classId),
      );

  bool _hasLeft(String personId) =>
      !(directory.find(personId)?.active ?? false);

  /// Whether a teacher is off on a date, or has left.
  bool isAway(String teacherId, DateTime date) =>
      _hasLeft(teacherId) ||
      absences().any(
        (a) =>
            a.teacherId == teacherId &&
            !dayOf(date).isBefore(dayOf(a.from)) &&
            !dayOf(date).isAfter(dayOf(a.to)),
      );

  /// Whether a lesson has yet to end.
  @override
  bool isAhead(DateTime date, int slot) =>
      dayOf(date).isAfter(clock.today) ||
      (sameDay(date, clock.today) &&
          periodForSlot(slot).end > clock.minuteOfDay);

  /// Cover for a lesson whose teacher has left, or null when it is over.
  Cover? _leftOpen(Lesson l, DateTime date) => !isAhead(date, l.slot)
      ? null
      : Cover(
          id: 'left-${dayKey(date)}-${l.classId}-${l.slot}',
          date: dayOf(date),
          classId: l.classId,
          slot: l.slot,
          absentTeacherId: l.teacherId,
        );

  @override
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

  @override
  Cover? coverFor(DateTime date, String classId, int slot) {
    if (_stored(date, classId, slot) case final cover?) return cover;
    final l = lesson(classId, date.weekday, slot);
    return l != null && _hasLeft(l.teacherId) ? _leftOpen(l, date) : null;
  }

  Cover? _stored(DateTime date, String classId, int slot) {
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

  DayLesson? nextForTeacher(String teacherId) => teacherDay(
    teacherId,
    clock.today,
  ).where((l) => l.period.start > clock.minuteOfDay).firstOrNull;

  DayLesson? _current(List<DayLesson> day) =>
      day.where((l) => l.period.contains(clock.minuteOfDay)).firstOrNull;

  /// The class ids and subjects a teacher takes each week, without repeats.
  List<({String classId, String subjectId})> teachingLoad(String teacherId) => {
    for (final l in _lessons.values)
      if (l.teacherId == teacherId)
        (classId: l.classId, subjectId: l.subjectId),
  }.toList()..sort((a, b) => a.classId.compareTo(b.classId));

  /// Distinct teachers of a class, each with their subject. Not those who have
  /// left, even while their lessons are still in their name.
  List<({String teacherId, String subjectId})> teachersOf(String classId) => {
    for (final l in _lessons.values)
      if (l.classId == classId && !_hasLeft(l.teacherId))
        (teacherId: l.teacherId, subjectId: l.subjectId),
  }.toList()..sort((a, b) => a.subjectId.compareTo(b.subjectId));

  String? teacherFor(String classId, String subjectId) => _lessons.values
      .where((l) => l.classId == classId && l.subjectId == subjectId)
      .firstOrNull
      ?.teacherId;

  /// Teachers who are in and have nothing in a slot on a date, so they could
  /// cover it.
  List<Staff> freeTeachers(DateTime date, int slot) => directory.teachers
      .where((t) => !isAway(t.id, date))
      .where((t) => teacherDay(t.id, date).every((l) => l.lesson.slot != slot))
      .toList();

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

  /// The class that has a room at a time, or null when it is empty.
  String? _inRoom(String room, int weekday, int slot, {String? except}) =>
      _lessons.values
          .where(
            (l) =>
                l.room == room &&
                l.weekday == weekday &&
                l.slot == slot &&
                l.classId != except,
          )
          .firstOrNull
          ?.classId;

  /// Why two lessons of one class cannot change places, or null when they can.
  SwapClash? swapClash(Lesson a, Lesson b) {
    for (final (l, there) in [(a, b), (b, a)]) {
      final taught = clash(
        l.teacherId,
        there.weekday,
        there.slot,
        except: l.classId,
      );
      final used = _inRoom(
        l.room,
        there.weekday,
        there.slot,
        except: l.classId,
      );
      if (taught ?? used case final other?) {
        return (lesson: l, there: there, room: taught == null, classId: other);
      }
    }
    return null;
  }

  // Actions ------------------------------------------------------------------

  /// Gives one lesson another subject, teacher or room, every week.
  void setLesson(Lesson lesson) {
    final old = _lessons[lesson.key]!;
    if (old.subjectId == lesson.subjectId &&
        old.teacherId == lesson.teacherId &&
        old.room == lesson.room) {
      return;
    }
    commit(() => _lessons = {..._lessons, lesson.key: lesson});
    realignCovers();
    final subject = DirectoryStore.subject(lesson.subjectId).name;
    final when = _when(lesson);
    final teacher = directory.nameOf(lesson.teacherId);
    _tellClass(
      lesson.classId,
      '$when is now $subject with $teacher in ${lesson.room}.',
    );
    if (old.teacherId == lesson.teacherId) {
      return _tellTeacher(
        lesson.teacherId,
        'Your ${lesson.classId} lesson has changed',
        '$when is now $subject in ${lesson.room}.',
      );
    }
    _tellTeacher(
      old.teacherId,
      'You no longer teach ${lesson.classId} on $when',
      '$teacher has the lesson from now on.',
    );
    _tellTeacher(
      lesson.teacherId,
      'You have a new lesson with ${lesson.classId}',
      '$subject on $when, in ${lesson.room}.',
    );
  }

  /// Swaps the subject, teacher and room of two slots in one class. Returns why
  /// it cannot, or null when it worked.
  SwapClash? swap(Lesson a, Lesson b) {
    if (swapClash(a, b) case final clash?) return clash;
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
    final lessons = _lessons, covers = _covers;
    commit(() => _lessons = {..._lessons, newA.key: newA, newB.key: newB});
    realignCovers();
    final about = newId('swap');
    _lastSwap = _Swap(
      about: about,
      before: (lessons, covers),
      after: (_lessons, _covers),
    );

    String now(Lesson l) =>
        '${DirectoryStore.subject(l.subjectId).name} is now '
        '${_when(l)}, in ${l.room}.';
    _tellClass(a.classId, '${now(newA)} ${now(newB)}', about: about);
    for (final teacher in {a.teacherId, b.teacherId}) {
      final theirs = [
        for (final l in [newA, newB])
          if (l.teacherId == teacher) l,
      ];
      _tellTeacher(
        teacher,
        theirs.length == 1
            ? 'Your ${a.classId} lesson has moved'
            : 'Your ${a.classId} lessons have moved',
        theirs.map(now).join(' '),
        about: about,
      );
    }
    return null;
  }

  /// Whether [undoSwap] would put things back exactly as they were. It would not
  /// once anything else in the timetable has changed.
  bool get canUndoSwap => switch (_lastSwap?.after) {
    (final lessons, final covers) =>
      identical(lessons, _lessons) && identical(covers, _covers),
    null => false,
  };

  /// Takes back the last swap, the news about it, and what it did to cover.
  void undoSwap() {
    if (!canUndoSwap) return;
    final _Swap(:about, before: (lessons, covers)) = _lastSwap!;
    final gone = _covers;
    commit(() {
      _lessons = lessons;
      _covers = covers;
      _lastSwap = null;
    });
    inbox.withdraw(about);
    // Whoever lost a lesson to cover has it again, and the other way round.
    List<Cover> onlyIn(List<Cover> some, List<Cover> others) => [
      for (final c in some)
        if (c.isAssigned && !others.any((o) => identical(o, c))) c,
    ];
    tellStandIns(given: onlyIn(covers, gone), taken: onlyIn(gone, covers));
  }

  /// Brings cover in line with who is away and what they teach. Called whenever
  /// either has changed.
  ///
  /// Everyone who is away gets cover for each lesson still to come. Cover that
  /// is no longer needed goes. A stand-in who cannot take a lesson after all
  /// gives it back, and has it again if they can and it is still open.
  void realignCovers() {
    bool needed(Cover c) =>
        lesson(c.classId, c.date.weekday, c.slot)?.teacherId ==
            c.absentTeacherId &&
        isAway(c.absentTeacherId, c.date);
    bool canTake(String teacherId, Cover c) =>
        !isAway(teacherId, c.date) &&
        weekly(
          teacherId: teacherId,
          weekday: c.date.weekday,
        ).every((l) => l.slot != c.slot);

    final next = <Cover>[], released = <Cover>[], returned = <Cover>[];
    for (final c in _covers) {
      final standIn = c.coverTeacherId;
      if (!isAhead(c.date, c.slot)) {
        next.add(c);
        continue;
      }
      final keep = needed(c);
      final taken = standIn != null && keep && canTake(standIn, c);
      if (standIn != null && !taken) released.add(c);
      if (keep) next.add(standIn != null && !taken ? c.release() : c);
    }
    late final batch = newId('batch');
    for (final (i, c) in next.indexed) {
      final standIn = c.returnsTo;
      if (standIn == null || c.isAssigned || !isAhead(c.date, c.slot)) continue;
      // They may have been given another lesson at that time since.
      final busy = next.any(
        (o) =>
            o.coverTeacherId == standIn &&
            o.slot == c.slot &&
            sameDay(o.date, c.date),
      );
      if (!busy && canTake(standIn, c)) {
        returned.add(next[i] = c.assign(standIn, batch: batch));
      }
    }
    final fresh = <Cover>[];
    for (final a in absences()) {
      final from = a.from.isBefore(clock.today) ? clock.today : dayOf(a.from);
      for (var d = from; !d.isAfter(dayOf(a.to)); d = addDays(d, 1)) {
        for (final l in weekly(teacherId: a.teacherId, weekday: d.weekday)) {
          if (!isAhead(d, l.slot)) continue;
          bool same(Cover c) =>
              c.slot == l.slot && c.classId == l.classId && sameDay(c.date, d);
          if (next.any(same) || fresh.any(same)) continue;
          fresh.add(
            Cover(
              id: newId('cov'),
              date: d,
              classId: l.classId,
              slot: l.slot,
              absentTeacherId: a.teacherId,
              note: a.note,
            ),
          );
        }
      }
    }
    if (next.length != _covers.length ||
        released.isNotEmpty ||
        returned.isNotEmpty ||
        fresh.isNotEmpty) {
      commit(() => _covers = [...next, ...fresh]);
    }
    tellStandIns(given: returned, taken: released);
    for (final follow in followers) {
      follow();
    }
  }

  /// Gives a lesson to a stand-in, or to nobody. Both the new one and whoever
  /// had it before are told.
  void assignCover(String coverId, String? teacherId) =>
      assignCovers([coverId], (_) => teacherId);

  /// Gives several lessons away at once, so that everyone hears of theirs in one
  /// message. [standIn] is asked for each lesson in turn, and finds the ones
  /// before it given.
  void assignCovers(
    Iterable<String> coverIds,
    String? Function(Cover cover) standIn,
  ) {
    final all = {for (final c in covers) c.id: c};
    final batch = newId('batch');
    final given = <Cover>[], taken = <Cover>[];
    for (final id in coverIds) {
      final cover = all[id];
      if (cover == null) continue;
      final teacher = standIn(cover);
      if (teacher == cover.coverTeacherId) continue;
      final next = cover.assign(teacher, batch: batch);
      _covers = _covers.any((c) => c.id == id)
          ? replaceWhere(_covers, (c) => c.id == id, (_) => next)
          : [..._covers, next];
      if (cover.isAssigned) taken.add(cover);
      if (next.isAssigned) given.add(next);
    }
    if (given.isEmpty && taken.isEmpty) return;
    commit();
    tellStandIns(given: given, taken: taken);
  }

  void _tellTeacher(
    String teacherId,
    String title,
    String body, {
    String? about,
  }) {
    if (_hasLeft(teacherId)) return;
    inbox.notify(
      [teacherId],
      kind: AlertKind.notice,
      title: title,
      body: body,
      link: 'timetable',
      about: about,
    );
  }

  void _tellClass(String classId, String body, {String? about}) {
    final reached = directory.reach(Audience(classIds: {classId}));
    // A parent may have children in other classes, so theirs names this one.
    for (final (role, title, link) in [
      (Role.student, 'Timetable changed', 'timetable'),
      (Role.parent, 'Timetable changed for $classId', 'timetable:$classId'),
    ]) {
      inbox.notify(
        [
          for (final p in reached)
            if (p.role == role) p.id,
        ],
        kind: AlertKind.notice,
        title: title,
        body: body,
        link: link,
        about: about,
      );
    }
  }

  /// `Tuesday, lesson 3`.
  static String _when(Lesson l) =>
      '${weekdayName(l.weekday)}, lesson ${l.slot}';

  @override
  String get key => 'timetable';

  @override
  Json toJson() => {
    'lessons': [for (final l in _lessons.values) l.toJson()],
    'covers': [for (final c in _covers) c.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _lastSwap = null;
    _lessons = {
      for (final l in json.list('lessons', Lesson.fromJson)) l.key: l,
    };
    _covers = json.list('covers', Cover.fromJson);
  });
}

typedef _Week = (Map<String, Lesson> lessons, List<Cover> covers);

/// A swap that can still be taken back, and what its news is filed under.
final class _Swap {
  const _Swap({required this.about, required this.before, required this.after});

  final String about;
  final _Week before;
  final _Week after;
}
