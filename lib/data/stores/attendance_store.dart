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

class AttendanceStore extends SchoolStore {
  AttendanceStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this._termStart,
    required this._recordedFrom,
    List<Register> registers = const [],
  }) : _registers = {for (final r in registers) _key(r.classId, r.date): r};

  final DirectoryStore directory;
  final InboxStore inbox;

  /// First day of term; attendance is counted from here.
  DateTime _termStart;

  /// Registers before this date come from the demo school's back story. From
  /// this date on, only registers somebody took are shown.
  DateTime _recordedFrom;

  Map<String, Register> _registers;

  /// Student id to days they have permission to miss.
  Map<String, Set<String>> _excused = {};

  DateTime get termStart => _termStart;

  static String _key(String classId, DateTime date) =>
      '$classId|${dayKey(date)}';

  /// The register for a class on a date, or null when it was never taken.
  Register? register(String classId, DateTime date) {
    if (!isSchoolDay(date)) return null;
    final saved = _registers[_key(classId, date)];
    if (saved != null) return saved;
    if (date.isBefore(_termStart) || !date.isBefore(_recordedFrom)) return null;
    return Register(
      classId: classId,
      date: dayOf(date),
      marks: {
        for (final s in directory.studentsIn(classId))
          if (!_beforeJoining(s, date)) s.id: _backStory(s, date),
      },
      takenBy: directory.classById(classId).homeroomTeacherId,
      takenAt: DateTime(date.year, date.month, date.day, 8, 14),
    );
  }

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

  /// A student's mark on a date, or null when there is no register yet.
  AttendanceMark? markFor(String studentId, DateTime date) {
    final student = directory.student(studentId);
    if (!isSchoolDay(date)) return null;
    final saved = _registers[_key(student.classId, date)];
    if (saved != null) return saved.marks[studentId];
    if (date.isBefore(_termStart) || !date.isBefore(_recordedFrom)) return null;
    if (_beforeJoining(student, date)) return null;
    return _backStory(student, date);
  }

  bool isExcused(String studentId, DateTime date) =>
      _excused[studentId]?.contains(dayKey(date)) ?? false;

  /// A starting point for today's register: everyone present, except students
  /// with approved leave.
  Map<String, AttendanceMark> suggested(String classId, DateTime date) => {
    for (final s in directory.studentsIn(classId))
      s.id: isExcused(s.id, date)
          ? AttendanceMark.excused
          : AttendanceMark.present,
  };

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
  /// anyone newly late or absent and, on a register that was already taken,
  /// anyone whose late or absent mark would change.
  List<Student> toTell(
    String classId,
    DateTime date,
    Map<String, AttendanceMark> marks,
  ) {
    final before = register(classId, date)?.marks;
    bool worrying(AttendanceMark? mark) =>
        mark == AttendanceMark.late || mark == AttendanceMark.absent;
    return [
      for (final MapEntry(key: id, value: mark) in marks.entries)
        if (before?[id] != mark && (worrying(mark) || worrying(before?[id])))
          directory.student(id),
    ];
  }

  // Actions ------------------------------------------------------------------

  void take({
    required String classId,
    required DateTime date,
    required Map<String, AttendanceMark> marks,
    required String by,
  }) {
    final before = _registers[_key(classId, date)];
    final register = Register(
      classId: classId,
      date: dayOf(date),
      marks: Map.unmodifiable(marks),
      takenBy: by,
      takenAt: now,
    );
    commit(() => _registers = {..._registers, _key(classId, date): register});
    for (final entry in marks.entries) {
      final changed = before?.marks[entry.key] != entry.value;
      if (!changed) continue;
      final student = directory.student(entry.key);
      final (title, body) = switch (entry.value) {
        AttendanceMark.absent => (
          '${student.firstName} was marked absent',
          'If this is a surprise, message the class teacher or call the office.',
        ),
        AttendanceMark.late => (
          '${student.firstName} arrived late',
          'The register shows a late arrival today.',
        ),
        _ => (null, null),
      };
      if (title == null) continue;
      inbox.notify(
        student.guardianIds,
        kind: AlertKind.attendance,
        title: title,
        body: body!,
        link: 'attendance:${student.id}',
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
    commit(
      () => _registers = {
        ..._registers,
        _key(classId, date): Register(
          classId: classId,
          date: before.date,
          marks: Map.unmodifiable(marks),
          takenBy: before.takenBy,
          takenAt: before.takenAt,
        ),
      },
    );
    final when = sameDay(date, now)
        ? 'today'
        : 'on ${_weekdays[date.weekday - 1]}';
    for (final s in told) {
      inbox.notify(
        s.guardianIds,
        kind: AlertKind.attendance,
        title: switch (marks[s.id]!) {
          AttendanceMark.present => '${s.firstName} was in school $when',
          AttendanceMark.late => '${s.firstName} arrived late $when',
          AttendanceMark.absent => '${s.firstName} was marked absent $when',
          AttendanceMark.excused => '${s.firstName} was excused $when',
        },
        body: '${directory.nameOf(by)} corrected the register.',
        link: 'attendance:${s.id}',
      );
    }
  }

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  /// Changes one mark on a register that has already been taken.
  void setMark(
    String studentId,
    DateTime date,
    AttendanceMark mark, {
    required String by,
  }) {
    final classId = directory.student(studentId).classId;
    final current = register(classId, date);
    take(
      classId: classId,
      date: date,
      marks: {...?current?.marks, studentId: mark},
      by: by,
    );
  }

  /// Records permission to be away. Registers already taken are corrected too.
  void excuse(String studentId, DateTime from, DateTime to) {
    final classId = directory.student(studentId).classId;
    commit(() {
      final days = {...?_excused[studentId]};
      for (var d = dayOf(from); !d.isAfter(dayOf(to)); d = addDays(d, 1)) {
        days.add(dayKey(d));
        final saved = _registers[_key(classId, d)];
        if (saved != null && saved.marks[studentId] == AttendanceMark.absent) {
          _registers = {
            ..._registers,
            _key(classId, d): Register(
              classId: classId,
              date: saved.date,
              marks: {...saved.marks, studentId: AttendanceMark.excused},
              takenBy: saved.takenBy,
              takenAt: saved.takenAt,
            ),
          };
        }
      }
      _excused = {..._excused, studentId: days};
    });
  }

  @override
  String get key => 'attendance';

  @override
  Json toJson() => {
    'termStart': _termStart.toIso8601String(),
    'recordedFrom': _recordedFrom.toIso8601String(),
    'registers': [for (final r in _registers.values) r.toJson()],
    'excused': {for (final e in _excused.entries) e.key: e.value.toList()},
  };

  @override
  void restore(Json json) => commit(() {
    _termStart = json.date('termStart');
    _recordedFrom = json.date('recordedFrom');
    _registers = {
      for (final r in json.list('registers', Register.fromJson))
        _key(r.classId, r.date): r,
    };
    _excused = {
      for (final e in json.object('excused').entries)
        e.key: (e.value! as List<Object?>).cast<String>().toSet(),
    };
  });
}
