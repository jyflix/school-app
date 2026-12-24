import '../models/models.dart';
import 'attendance_store.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';
import 'timetable_store.dart';

/// Time off. Approving a student's leave excuses them on the register;
/// approving a teacher's leave opens cover for their lessons.
class LeaveStore extends SchoolStore {
  LeaveStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.attendance,
    required this.timetable,
    required List<LeaveRequest> requests,
  }) : _requests = [...requests] {
    timetable.absences = () => [
      for (final r in _requests)
        if (r.status == LeaveStatus.approved)
          if (directory.find(r.personId) case Staff(active: true))
            (teacherId: r.personId, from: r.from, to: r.to, note: r.kind.label),
    ];
  }

  final DirectoryStore directory;
  final InboxStore inbox;
  final AttendanceStore attendance;
  final TimetableStore timetable;

  List<LeaveRequest> _requests;

  LeaveRequest? request(String id) =>
      _requests.where((r) => r.id == id).firstOrNull;

  /// Requests someone made (for themselves or a child), newest first.
  List<LeaveRequest> madeBy(String personId) =>
      _requests.where((r) => r.requestedBy == personId).toList()
        ..sort((a, b) => b.requestedAt.compareTo(a.requestedAt));

  /// Requests waiting on, or decided by, an approver. Pending first.
  List<LeaveRequest> forApprover(String personId) =>
      _requests.where((r) => r.approverId == personId).toList()..sort((a, b) {
        final ap = a.status == LeaveStatus.pending ? 0 : 1;
        final bp = b.status == LeaveStatus.pending ? 0 : 1;
        return ap != bp ? ap - bp : b.requestedAt.compareTo(a.requestedAt);
      });

  List<LeaveRequest> pendingFor(String approverId) =>
      forApprover(approverId)
          .where((r) => r.status == LeaveStatus.pending)
          .toList();

  /// Staff with approved leave on a date.
  List<Staff> staffAway(DateTime date) => [
    for (final r in _requests)
      if (r.status == LeaveStatus.approved && r.covers(date))
        if (directory.find(r.personId) case final Staff s when s.active) s,
  ];

  /// Student leave goes to the class teacher; staff leave to the principal.
  void apply({
    required String personId,
    required String requestedBy,
    required LeaveKind kind,
    required DateTime from,
    required DateTime to,
    required String reason,
  }) {
    final person = directory.person(personId);
    final approver = person is Student
        ? directory.homeroomTeacherOf(personId)
        : directory.firstWithRole(Role.admin);
    final r = LeaveRequest(
      id: newId('leave'),
      personId: personId,
      requestedBy: requestedBy,
      approverId: approver.id,
      kind: kind,
      from: from,
      to: to,
      reason: reason,
      requestedAt: now,
    );
    commit(() => _requests = [r, ..._requests]);
    inbox.notify(
      [approver.id],
      kind: AlertKind.leave,
      title: 'Leave request for ${person.displayName}',
      body:
          '${r.schoolDays} school ${r.schoolDays == 1 ? 'day' : 'days'}. '
          '$reason',
      link: 'leave:${r.id}',
    );
  }

  void decide(String requestId, {required bool approve, String reply = ''}) {
    final r = _requests.firstWhere((r) => r.id == requestId);
    if (r.status != LeaveStatus.pending) return;
    final status = approve ? LeaveStatus.approved : LeaveStatus.declined;
    commit(
      () => _requests = replaceWhere(
        _requests,
        (r) => r.id == requestId,
        (r) => r.decide(status, reply, now),
      ),
    );
    final person = directory.person(r.personId);
    if (approve && person is Student) {
      attendance.excuse(person.id, r.from, r.to);
    }
    if (approve && person.role == Role.teacher) {
      timetable.realignCovers();
    }
    inbox.notify(
      [r.requestedBy],
      kind: AlertKind.leave,
      title: approve ? 'Leave approved' : 'Leave not approved',
      body: reply.isNotEmpty
          ? reply
          : approve
          ? '${person.firstName} is marked as excused for those days.'
          : 'Message ${directory.nameOf(r.approverId)} to talk it over.',
      link: 'leave:$requestId',
    );
  }

  void withdraw(String requestId) => commit(
    () => _requests = _requests
        .where((r) => r.id != requestId || r.status != LeaveStatus.pending)
        .toList(),
  );

  @override
  String get key => 'leave';

  @override
  Json toJson() => {
    'requests': [for (final r in _requests) r.toJson()],
  };

  @override
  void restore(Json json) =>
      commit(() => _requests = json.list('requests', LeaveRequest.fromJson));
}
