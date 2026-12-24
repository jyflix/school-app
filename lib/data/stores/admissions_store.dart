import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

class AdmissionsStore extends SchoolStore {
  AdmissionsStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<Applicant> applicants,
  }) : _applicants = [...applicants];

  final DirectoryStore directory;
  final InboxStore inbox;

  List<Applicant> _applicants;

  List<Applicant> get applicants => List.unmodifiable(_applicants);

  /// Longest waiting first.
  List<Applicant> at(AdmissionStage stage) =>
      _applicants.where((a) => a.stage == stage).toList()
        ..sort((a, b) => a.enquiredOn.compareTo(b.enquiredOn));

  void add({
    required String name,
    required int grade,
    required String guardianName,
    required String phone,
    String note = '',
  }) {
    final a = Applicant(
      id: newId('app'),
      name: name,
      grade: grade,
      guardianName: guardianName,
      phone: phone,
      enquiredOn: now,
      note: note,
    );
    commit(() => _applicants = [a, ..._applicants]);
    inbox.notify(
      [directory.firstWithRole(Role.admin).id],
      kind: AlertKind.visitor,
      title: 'New enquiry for Grade $grade',
      body: '$name, from $guardianName.',
      link: 'admissions',
    );
  }

  /// Moves an applicant to a stage. Someone who has a class is a student, so
  /// they stay where they are.
  void move(String id, AdmissionStage stage) => commit(
    () => _applicants = replaceWhere(
      _applicants,
      (a) => a.id == id && a.stage != AdmissionStage.enrolled,
      (a) => a.copyWith(stage: stage),
    ),
  );

  void setNote(String id, String note) => commit(
    () => _applicants = replaceWhere(
      _applicants,
      (a) => a.id == id,
      (a) => a.copyWith(note: note),
    ),
  );

  /// Takes a family off the list when they no longer want a place.
  void remove(String id) =>
      commit(() => _applicants = _applicants.where((a) => a.id != id).toList());

  /// Turns an applicant into a student in [classId]. Null when they are one
  /// already, or have been taken off the list.
  Student? enrol(String id, String classId) {
    final a = _applicants.where((a) => a.id == id).firstOrNull;
    if (a == null || a.stage == AdmissionStage.enrolled) return null;
    final student = directory.enrol(
      name: a.name,
      classId: classId,
      guardianName: a.guardianName,
      guardianPhone: a.phone,
    );
    move(id, AdmissionStage.enrolled);
    final teacher = directory.classById(classId).homeroomTeacherId;
    inbox.notify(
      [if (directory.person(teacher).active) teacher],
      kind: AlertKind.notice,
      title: '${a.name} is joining $classId',
      body: 'A new student for your class.',
      link: 'studentProfile:${student.id}',
    );
    return student;
  }

  @override
  String get key => 'admissions';

  @override
  Json toJson() => {
    'applicants': [for (final a in _applicants) a.toJson()],
  };

  @override
  void restore(Json json) =>
      commit(() => _applicants = json.list('applicants', Applicant.fromJson));
}
