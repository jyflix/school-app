import '../../data/data.dart';

/// What has been marked on one register and not saved yet.
class RegisterDraft {
  final marks = <String, AttendanceMark>{};

  /// Students ticked as present without being tapped one by one.
  final ticked = <String>{};

  bool get isEmpty => marks.isEmpty && ticked.isEmpty;
}

/// One class on one day: what is saved, and what has been marked on top of it.
class RegisterSheet {
  RegisterSheet({
    required this.schoolClass,
    required this.date,
    required this.students,
    required this.saved,
    required Map<String, AttendanceMark> suggested,
    required this._draft,
  }) : _suggested = suggested,
       marks = {
         for (final s in students)
           s.id: _draft?.marks[s.id] ?? saved?.marks[s.id] ?? suggested[s.id]!,
       };

  final SchoolClass schoolClass;
  final DateTime date;
  final List<Student> students;

  /// The register as it stands, or null when nobody has taken it.
  final Register? saved;
  final Map<String, AttendanceMark> marks;
  final Map<String, AttendanceMark> _suggested;
  final RegisterDraft? _draft;

  bool get isTaken => saved != null;

  /// Whether any mark differs from what is saved.
  bool get isChanged => _draft?.marks.isNotEmpty ?? false;

  bool isTicked(String id) =>
      isTaken ||
      (_draft?.marks.containsKey(id) ?? false) ||
      (_draft?.ticked.contains(id) ?? false);

  /// Whether to offer "Excused" without being asked: there is approved leave,
  /// or it is already set.
  bool mayExcuse(String id) =>
      marks[id] == AttendanceMark.excused ||
      _suggested[id] == AttendanceMark.excused;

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
    AttendanceMark.absent when _suggested[id] == AttendanceMark.excused =>
      AttendanceMark.excused,
    AttendanceMark.absent || AttendanceMark.excused => AttendanceMark.present,
  };
}
