import '../../data/data.dart';

/// What has been marked on one register and not saved yet.
class RegisterDraft {
  /// Each mark, with what the seat said when it was given.
  final _marks = <String, ({AttendanceMark mark, AttendanceMark over})>{};

  /// Students ticked as present without being tapped one by one.
  final ticked = <String>{};

  void mark(String id, AttendanceMark mark, {required AttendanceMark over}) =>
      _marks[id] = (mark: mark, over: over);

  void unmark(String id) => _marks.remove(id);

  /// The mark someone was given, or null. It gives way once more is [known]
  /// about them than back then: that they have the day off, say, or that the
  /// front desk saw them come in. "Present" is what a seat says when nothing is
  /// known, so it takes the place of nothing.
  AttendanceMark? markOf(String id, {required AttendanceMark known}) =>
      switch (_marks[id]) {
        (:final mark, :final over)
            when known == over || known == AttendanceMark.present =>
          mark,
        _ => null,
      };
}

/// Something a register shows beside a mark. The short words fit on a seat, and
/// the full ones follow the mark in a sentence.
typedef SeatNote = ({String short, String full, bool gone});

/// One class on one day: what is known, and what has been marked on top of it.
class RegisterSheet {
  RegisterSheet(
    AttendanceStore attendance, {
    required this.schoolClass,
    required this.date,
    required this._draft,
    this.arrivals = const {},
    this.notes = const {},
  }) : students = attendance.directory.studentsIn(schoolClass.id),
       saved = attendance.register(schoolClass.id, date),
       known = attendance.suggested(schoolClass.id, date);

  final SchoolClass schoolClass;
  final DateTime date;
  final List<Student> students;

  /// The register as it stands, or null when nobody has taken it.
  final Register? saved;

  /// What each seat says before anyone taps it: the mark that is saved or,
  /// until there is one, what the front desk and approved leave say.
  final Map<String, AttendanceMark> known;
  final RegisterDraft? _draft;

  /// What has been marked here since.
  late final _marked = {
    for (final s in students) s.id: ?_draft?.markOf(s.id, known: known[s.id]!),
  };

  late final marks = {...known, ..._marked};

  /// When the front desk logged each student who came in late.
  final Map<String, SeatNote> arrivals;

  /// Where students are who are not in the room, or who may not be coming.
  final Map<String, SeatNote> notes;

  /// What to add to a student's mark. An arrival time goes with being late, and
  /// having left early with having been there.
  SeatNote? noteFor(String id) => switch (marks[id]!) {
    AttendanceMark.late => notes[id] ?? arrivals[id],
    AttendanceMark.present => notes[id],
    AttendanceMark.absent || AttendanceMark.excused => null,
  };

  /// Whether any late mark here came from the front desk.
  bool get hasArrivals =>
      arrivals.keys.any((id) => marks[id] == AttendanceMark.late);

  bool get isTaken => saved != null;

  /// Whether any mark differs from what is saved.
  bool get isChanged =>
      _marked.entries.any((e) => e.value != saved?.marks[e.key]);

  /// Whether leaving would lose something. Ticks are no use any more once
  /// somebody has taken the register.
  bool get isUnsaved =>
      isChanged || (!isTaken && (_draft?.ticked.isNotEmpty ?? false));

  bool isTicked(String id) =>
      isTaken ||
      _marked.containsKey(id) ||
      (_draft?.ticked.contains(id) ?? false);

  /// Whether to offer "Excused" without being asked: there is approved leave,
  /// or it is already set.
  bool mayExcuse(String id) =>
      marks[id] == AttendanceMark.excused ||
      known[id] == AttendanceMark.excused;

  /// Present as far as anyone knows, but not ticked yet.
  Set<String> get waiting => {
    for (final s in students)
      if (marks[s.id] == AttendanceMark.present && !isTicked(s.id)) s.id,
  };

  /// Whether anyone has been marked late or absent.
  bool get hasExceptions => marks.values.any(
    (m) => m == AttendanceMark.late || m == AttendanceMark.absent,
  );

  /// The mark a tap moves on to. Someone with leave goes back to excused.
  AttendanceMark next(String id) => switch (marks[id]!) {
    AttendanceMark.present => AttendanceMark.late,
    AttendanceMark.late => AttendanceMark.absent,
    AttendanceMark.absent when known[id] == AttendanceMark.excused =>
      AttendanceMark.excused,
    AttendanceMark.absent || AttendanceMark.excused => AttendanceMark.present,
  };
}
