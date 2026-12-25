import '../hash.dart';
import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Counts over a span of school days.
final class AttendanceSummary {
  const AttendanceSummary({
    required this.present,
    required this.late,
    required this.absent,
    required this.excused,
  });

  final int present;
  final int late;
  final int absent;
  final int excused;

  int get days => present + late + absent + excused;

  /// Share of days in school. Late still counts as in school.
  double get rate => days == 0 ? 1 : (present + late) / days;
}

/// Registers, late arrivals and permission to be away.
///
/// A mark belongs to the student. Each is kept once, on the register it was
/// made on, and follows them when they change class.
class AttendanceStore extends SchoolStore {
  AttendanceStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this._termStart,
    required this._recordedFrom,
    List<Register> registers = const [],
    List<LateArrival> lates = const [],
  }) : _lates = [...lates],
       _firstLeads = {
         for (final c in directory.classes) c.id: c.homeroomTeacherId,
       } {
    _registers = _byDay(registers);
  }

  final DirectoryStore directory;
  final InboxStore inbox;

  /// First day of term; attendance is counted from here.
  DateTime _termStart;

  /// Registers before this date come from the demo school's back story. From
  /// this date on, only registers somebody took are shown.
  DateTime _recordedFrom;

  /// Who took the registers of the back story, whoever has the class now.
  final Map<String, String> _firstLeads;

  /// Day, then class id, to the register as it was saved. It may hold students
  /// who have changed class since, so read it through [register] or [markFor].
  Map<String, Map<String, Register>> _registers = const {};

  /// What the front desk logged as students came in after the bell.
  List<LateArrival> _lates;

  /// Student id to the days they have permission to miss, each with the mark it
  /// took the place of, if there was one.
  Map<String, Map<String, AttendanceMark?>> _excused = {};

  /// Day and student id to when their [standing] was last changed. Only what
  /// changed today is worth keeping.
  Map<String, DateTime> _changed = {};

  DateTime get termStart => _termStart;

  static Map<String, Map<String, Register>> _byDay(List<Register> all) {
    final days = <String, Map<String, Register>>{};
    for (final r in all) {
      (days[dayKey(r.date)] ??= {})[r.classId] = r;
    }
    return days;
  }

  /// The register for a class on a date, or null when it was never taken. It
  /// lists whoever is in the class now, each with their own mark. Someone who
  /// joined after it was taken, and has no mark from another class, is not on
  /// it.
  Register? register(String classId, DateTime date) {
    final saved = _registers[dayKey(date)]?[classId];
    if (saved == null && !_inBackStory(date)) return null;
    return Register(
      classId: classId,
      date: dayOf(date),
      marks: Map.unmodifiable({
        for (final s in directory.studentsIn(classId))
          s.id: ?markFor(s.id, date),
      }),
      takenBy: saved?.takenBy ?? _firstLeads[classId]!,
      takenAt:
          saved?.takenAt ?? DateTime(date.year, date.month, date.day, 8, 14),
    );
  }

  /// The register a student's mark was made on, which can be that of a class
  /// they have since left. Null when they have no mark.
  Register? registerWith(String studentId, DateTime date) =>
      _savedWith(studentId, date) ??
      (markFor(studentId, date) == null
          ? null
          : register(directory.student(studentId).classId, date));

  Register? _savedWith(String studentId, DateTime date) =>
      _registers[dayKey(date)]?.values
          .where((r) => r.marks.containsKey(studentId))
          .firstOrNull;

  bool _inBackStory(DateTime date) =>
      isSchoolDay(date) &&
      !date.isBefore(_termStart) &&
      date.isBefore(_recordedFrom);

  static bool _beforeJoining(Student s, DateTime date) =>
      s.joinedOn != null && date.isBefore(s.joinedOn!);

  AttendanceMark _backStory(Student s, DateTime date) {
    final habit = stableUnit('habit-${s.id}');
    // Most students miss a day or two a term; a few miss many more.
    final absent = habit > 0.93 ? 0.17 : 0.012 + habit * 0.045;
    final late = habit < 0.1 ? 0.1 : 0.015 + habit * 0.03;
    final roll = stableUnit('${s.id}/${dayKey(date)}');
    if (roll < absent) {
      return roll < absent * 0.4
          ? AttendanceMark.excused
          : AttendanceMark.absent;
    }
    return roll < absent + late ? AttendanceMark.late : AttendanceMark.present;
  }

  /// A student's mark on a date, or null when nobody has marked them.
  AttendanceMark? markFor(String studentId, DateTime date) {
    final saved = _savedWith(studentId, date);
    if (saved != null) return saved.marks[studentId];
    if (!_inBackStory(date)) return null;
    final student = directory.student(studentId);
    return _beforeJoining(student, date) ? null : _backStory(student, date);
  }

  /// Their mark or, until they have one, what the front desk and approved leave
  /// say. Null when nothing is known.
  AttendanceMark? standing(String studentId, DateTime date) =>
      markFor(studentId, date) ??
      (arrivalOf(studentId, date) != null
          ? AttendanceMark.late
          : isExcused(studentId, date)
          ? AttendanceMark.excused
          : null);

  /// Since when they have had that [standing]: when it was last changed, or when
  /// the register was taken. Null for leave that was approved before today.
  DateTime? standingSince(String studentId, DateTime date) =>
      _changed[_changeKey(studentId, date)] ??
      registerWith(studentId, date)?.takenAt;

  static String _changeKey(String studentId, DateTime date) =>
      '${dayKey(date)}/$studentId';

  /// Notes the time for everyone whose standing is about to become another.
  void _noteChanges(DateTime date, Map<String, AttendanceMark> marks) =>
      _changed = {
        for (final e in _changed.entries)
          if (sameDay(e.value, now)) e.key: e.value,
        for (final MapEntry(key: id, value: mark) in marks.entries)
          if (standing(id, date) != mark) _changeKey(id, date): now,
      };

  bool isExcused(String studentId, DateTime date) =>
      _excused[studentId]?.containsKey(dayKey(date)) ?? false;

  /// Newest first.
  List<LateArrival> latesOn(DateTime date) =>
      _lates.where((l) => sameDay(l.at, date)).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  /// When the front desk saw a student come in late, or null when it did not.
  LateArrival? arrivalOf(String studentId, DateTime date) =>
      latesOn(date).where((l) => l.studentId == studentId).firstOrNull;

  /// A starting point for a register: everyone present, except students the
  /// front desk saw come in late, and those with approved leave who have not
  /// turned up. A mark from the class they were in this morning is kept.
  Map<String, AttendanceMark> suggested(String classId, DateTime date) => {
    for (final s in directory.studentsIn(classId))
      s.id: standing(s.id, date) ?? AttendanceMark.present,
  };

  /// The days between two dates, up to today, on which a student was in school
  /// as far as the register or the front desk knows.
  List<DateTime> daysInSchool(String studentId, DateTime from, DateTime to) => [
    for (final d in schoolDays(from: from, to: to))
      if (standing(studentId, d) case .present || .late) d,
  ];

  AttendanceSummary summary(String studentId, {DateTime? from, DateTime? to}) =>
      _count([
        for (final d in schoolDays(from: from, to: to)) markFor(studentId, d),
      ]);

  /// School days from the start of term (or [from]) up to today (or [to]).
  List<DateTime> schoolDays({DateTime? from, DateTime? to}) {
    final last = dayOf(to ?? clock.today);
    return [
      for (
        var d = dayOf(from ?? _termStart);
        !d.isAfter(last);
        d = addDays(d, 1)
      )
        if (isSchoolDay(d)) d,
    ];
  }

  AttendanceSummary _count(Iterable<AttendanceMark?> marks) {
    var p = 0, l = 0, a = 0, e = 0;
    for (final m in marks) {
      switch (m) {
        case AttendanceMark.present:
          p++;
        case AttendanceMark.late:
          l++;
        case AttendanceMark.absent:
          a++;
        case AttendanceMark.excused:
          e++;
        case null:
          break;
      }
    }
    return AttendanceSummary(present: p, late: l, absent: a, excused: e);
  }

  /// Everyone's marks for one class or the whole school on a date.
  AttendanceSummary onDate(DateTime date, {String? classId}) => _count([
    for (final c in directory.classes)
      if (classId == null || c.id == classId)
        ...?register(c.id, date)?.marks.values,
  ]);

  /// How many classes have taken the register on a date.
  int registersTaken(DateTime date) =>
      directory.classes.where((c) => register(c.id, date) != null).length;

  /// Consecutive school days, up to today, without an absence or late mark.
  int streak(String studentId) {
    var n = 0;
    for (final d in schoolDays().reversed) {
      final mark = markFor(studentId, d);
      if (mark == null) continue; // today's register may not be taken yet
      if (mark != AttendanceMark.present) break;
      n++;
    }
    return n;
  }

  /// Students whose families would hear about [marks] if they were saved now:
  /// anyone whose late or absent mark is new, changed or taken away. A family
  /// the front desk already told about a late arrival is not told again.
  List<Student> toTell(
    String classId,
    DateTime date,
    Map<String, AttendanceMark> marks,
  ) {
    bool worrying(AttendanceMark? mark) =>
        mark == AttendanceMark.late || mark == AttendanceMark.absent;
    return [
      for (final MapEntry(key: id, value: mark) in marks.entries)
        if (_lastHeard(id, date) case final heard
            when heard != mark && (worrying(mark) || worrying(heard)))
          directory.student(id),
    ];
  }

  /// What a family believes about a day: the register or, until it is taken,
  /// what the front desk logged.
  AttendanceMark? _lastHeard(String studentId, DateTime date) =>
      markFor(studentId, date) ??
      (arrivalOf(studentId, date) == null ? null : AttendanceMark.late);

  // Actions ------------------------------------------------------------------

  /// Takes a register for the first time, and tells the families in [toTell].
  void take({
    required String classId,
    required DateTime date,
    required Map<String, AttendanceMark> marks,
    required String by,
  }) {
    final told = toTell(classId, date, marks);
    _save(
      Register(
        classId: classId,
        date: dayOf(date),
        marks: marks,
        takenBy: by,
        takenAt: now,
      ),
    );
    for (final s in told) {
      final mark = marks[s.id]!;
      _tell(
        s,
        date,
        mark,
        mark == AttendanceMark.absent
            ? 'If this is a surprise, message the class teacher or call the '
                  'office.'
            : '${directory.nameOf(by)} took the register.',
      );
    }
  }

  /// Changes a register that was already taken, on any day, and tells only the
  /// families in [toTell]. The register keeps when it was taken and by whom.
  void correct({
    required String classId,
    required DateTime date,
    required Map<String, AttendanceMark> marks,
    required String by,
  }) {
    final before = register(classId, date);
    if (before == null) return;
    final told = toTell(classId, date, marks);
    _save(before.withMarks(marks));
    for (final s in told) {
      _tell(
        s,
        date,
        marks[s.id]!,
        '${directory.nameOf(by)} corrected the register.',
      );
    }
  }

  void _tell(Student s, DateTime date, AttendanceMark mark, String body) {
    final when = sameDay(date, now)
        ? 'today'
        : 'on ${_weekdays[date.weekday - 1]}';
    inbox.notify(
      s.guardianIds,
      kind: AlertKind.attendance,
      title: switch (mark) {
        AttendanceMark.present => '${s.firstName} was in school $when',
        AttendanceMark.late => '${s.firstName} arrived late $when',
        AttendanceMark.absent => '${s.firstName} was marked absent $when',
        AttendanceMark.excused => '${s.firstName} was excused $when',
      },
      body: body,
      link: 'attendance:${s.id}',
    );
  }

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  /// Keeps a register. Marks of students who have left the class since it was
  /// taken stay on it, and nobody ends up with two marks for one day.
  void _save(Register register) => commit(() {
    _noteChanges(register.date, register.marks);
    final day = _registers[dayKey(register.date)] ?? const {};
    _registers = {
      ..._registers,
      dayKey(register.date): {
        for (final r in day.values)
          if (r.classId != register.classId)
            r.classId: r.withMarks({
              for (final MapEntry(:key, :value) in r.marks.entries)
                if (!register.marks.containsKey(key)) key: value,
            }),
        register.classId: register.withMarks({
          ...?day[register.classId]?.marks,
          ...register.marks,
        }),
      },
    };
  });

  /// Changes one student's mark on a day whose register was taken. Tells
  /// nobody.
  void _setMark(String studentId, DateTime date, AttendanceMark mark) {
    final student = directory.student(studentId);
    if (_beforeJoining(student, date)) return;
    final on = registerWith(studentId, date) ?? register(student.classId, date);
    if (on != null) _save(on.withMarks({...on.marks, studentId: mark}));
  }

  /// Logs a student who came in after the bell and tells their family. A
  /// register that has been taken now says late; one that has not will start
  /// from there.
  void logLate(String studentId, String reason) {
    if (arrivalOf(studentId, now) != null) return;
    final arrival = LateArrival(
      id: newId('late'),
      studentId: studentId,
      at: now,
      reason: reason,
      replaced: markFor(studentId, now),
    );
    commit(() => _lates = [arrival, ..._lates]);
    _setMark(studentId, now, AttendanceMark.late);
    final student = directory.student(studentId);
    inbox.notify(
      student.guardianIds,
      kind: AlertKind.attendance,
      title: '${student.firstName} arrived late',
      body: reason,
      link: 'attendance:$studentId',
      about: arrival.id,
    );
  }

  /// Takes a late arrival off the log when it was a mistake. The register goes
  /// back to what it said, and a family that had read the news is told.
  void undoLate(String arrivalId) {
    final arrival = _lates.where((l) => l.id == arrivalId).firstOrNull;
    if (arrival == null) return;
    final LateArrival(:studentId, :at, :replaced) = arrival;
    commit(() => _lates = _lates.where((l) => l.id != arrivalId).toList());
    // A register that was taken after the log began from there, so whoever took
    // it had them in the room.
    if (markFor(studentId, at) == AttendanceMark.late) {
      _setMark(studentId, at, replaced ?? AttendanceMark.present);
      // Leave that was approved since had left the day alone.
      if (isExcused(studentId, at)) {
        unexcuse(studentId, at);
        excuse(studentId, at, at);
      }
    }
    final student = directory.student(studentId);
    final mark = markFor(studentId, at);
    inbox.notify(
      inbox.withdraw(arrivalId),
      kind: AlertKind.attendance,
      title: '${student.firstName} was not late',
      body: mark == null || mark == AttendanceMark.present
          ? 'The front desk logged it by mistake.'
          : 'The front desk logged it by mistake. The register says '
                '${mark.name}.',
      link: 'attendance:$studentId',
    );
  }

  /// Records permission to be away. Days that already have a mark are
  /// corrected, whatever it was, except one on which the front desk saw the
  /// student come in: they were in school for part of it, and it stays late.
  void excuse(String studentId, DateTime from, DateTime to) {
    final marked = [
      for (final d in schoolDays(from: from, to: to))
        if (arrivalOf(studentId, d) == null) d,
    ];
    commit(() {
      for (final d in marked) {
        _noteChanges(d, {studentId: AttendanceMark.excused});
      }
      _excused = {
        ..._excused,
        studentId: {
          for (var d = dayOf(from); !d.isAfter(dayOf(to)); d = addDays(d, 1))
            dayKey(d): null,
          for (final d in marked) dayKey(d): markFor(studentId, d),
          // Permission given twice still knows the mark from before the first.
          ...?_excused[studentId],
        },
      };
    });
    for (final d in marked) {
      _setMark(studentId, d, AttendanceMark.excused);
    }
  }

  /// Takes back permission to be away on a day. A mark it changed goes back to
  /// what it was, unless the register has been corrected since.
  void unexcuse(String studentId, DateTime date) {
    if (!isExcused(studentId, date)) return;
    final before = _excused[studentId]![dayKey(date)];
    commit(
      () => _excused = {
        ..._excused,
        studentId: {..._excused[studentId]!}..remove(dayKey(date)),
      },
    );
    if (before != null && markFor(studentId, date) == AttendanceMark.excused) {
      _setMark(studentId, date, before);
    }
  }

  @override
  String get key => 'attendance';

  @override
  Json toJson() => {
    'termStart': _termStart.toIso8601String(),
    'recordedFrom': _recordedFrom.toIso8601String(),
    'registers': [
      for (final day in _registers.values)
        for (final r in day.values) r.toJson(),
    ],
    'lates': [for (final l in _lates) l.toJson()],
    'excused': {
      for (final e in _excused.entries)
        e.key: {for (final d in e.value.entries) d.key: d.value?.name},
    },
    'changed': {
      for (final e in _changed.entries) e.key: e.value.toIso8601String(),
    },
  };

  @override
  void restore(Json json) => commit(() {
    _termStart = json.date('termStart');
    _recordedFrom = json.date('recordedFrom');
    _registers = _byDay(json.list('registers', Register.fromJson));
    _lates = json.list('lates', LateArrival.fromJson);
    _excused = {
      for (final e in json.object('excused').entries)
        e.key: switch (e.value) {
          final Map<Object?, Object?> days => {
            for (final MapEntry(:key, :value) in days.entries)
              key! as String: value == null
                  ? null
                  : AttendanceMark.values.byName(value as String),
          },
          // Saved before the marks were kept.
          final days => {for (final d in days! as List) d as String: null},
        },
    };
    final changed = json.object('changed');
    _changed = {for (final id in changed.keys) id: changed.date(id)};
  });
}
