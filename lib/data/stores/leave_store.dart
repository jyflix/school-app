import 'package:intl/intl.dart';

import '../models/models.dart';
import 'attendance_store.dart';
import 'canteen_store.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';
import 'timetable_store.dart';

/// Time off. Approving a student's leave excuses them on the register and
/// cancels their lunches; approving a teacher's leave opens cover for their
/// lessons.
///
/// A request waits with whoever looks after the class now. When that changes,
/// the request moves on to them. While the person it is for has left, it waits
/// with nobody, and is on no list.
class LeaveStore extends SchoolStore {
  LeaveStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.attendance,
    required this.timetable,
    required this.canteen,
    required List<LeaveRequest> requests,
  }) : _requests = [...requests] {
    directory.addListener(_handOver);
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
  final CanteenStore canteen;

  List<LeaveRequest> _requests;

  Iterable<LeaveRequest> get _listed =>
      _requests.where((r) => r.approverId.isNotEmpty);

  LeaveRequest? request(String id) =>
      _listed.where((r) => r.id == id).firstOrNull;

  /// Requests someone made (for themselves or a child), newest first.
  List<LeaveRequest> madeBy(String personId) =>
      _listed.where((r) => r.requestedBy == personId).toList()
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
  Staff approverFor(Person person) => person is Student
      ? directory.homeroomTeacherOf(person.id)
      : directory.firstWithRole(Role.admin);

  void apply({
    required String personId,
    required String requestedBy,
    required LeaveKind kind,
    required DateTime from,
    required DateTime to,
    required String reason,
  }) {
    final person = directory.person(personId);
    final r = LeaveRequest(
      id: newId('leave'),
      personId: personId,
      requestedBy: requestedBy,
      approverId: approverFor(person).id,
      kind: kind,
      from: from,
      to: to,
      reason: reason,
      requestedAt: now,
    );
    commit(() => _requests = [r, ..._requests]);
    _tellApprover(r);
  }

  void _tellApprover(LeaveRequest r) {
    // The principal's own time off comes back to them.
    if (r.approverId == r.requestedBy || r.approverId.isEmpty) return;
    inbox.notify(
      [r.approverId],
      kind: AlertKind.leave,
      title: 'Leave request for ${directory.nameOf(r.personId)}',
      body:
          '${r.schoolDays} school ${r.schoolDays == 1 ? 'day' : 'days'}. '
          '${r.reason}',
      link: 'leave:${r.id}',
      about: r.id,
    );
  }

  String _waitsWith(LeaveRequest r) {
    final person = directory.person(r.personId);
    return person.active ? approverFor(person).id : '';
  }

  /// Passes waiting requests on after a class teacher has left or changed, or a
  /// student has moved class or left.
  void _handOver() {
    final moved = [
      for (final r in _requests)
        if (r.status == LeaveStatus.pending)
          if (_waitsWith(r) case final id when id != r.approverId) r.sendTo(id),
    ];
    if (moved.isEmpty) return;
    commit(() {
      for (final r in moved) {
        _requests = replaceWhere(_requests, (x) => x.id == r.id, (_) => r);
      }
    });
    for (final r in moved) {
      inbox.withdraw(r.id);
      _tellApprover(r);
    }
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
    var lunches = const <MealOrder>[];
    if (approve && person is Student) {
      attendance.excuse(person.id, r.from, r.to);
      // Someone who came in after all still eats.
      lunches = canteen.cancelAhead(
        person.id,
        on: (day) =>
            r.covers(day) &&
            attendance.standing(person.id, day) == AttendanceMark.excused,
      );
    }
    if (approve && person.role == Role.teacher) {
      timetable.realignCovers();
    }
    inbox.markAbout(r.approverId, 'leave:$requestId');
    if (r.approverId == r.requestedBy) return;
    final approver = directory.nameOf(r.approverId);
    inbox.notify(
      [r.requestedBy],
      kind: AlertKind.leave,
      title: approve ? 'Leave approved' : 'Leave not approved',
      body: [
        if (reply.isNotEmpty)
          reply
        else if (approve) ...[
          if (person is Staff) '$approver said yes.',
          ?effectOf(r),
        ] else
          'Message $approver to talk it over.',
        ?switch (lunches) {
          [] => null,
          [final one] =>
            'Lunch on ${DateFormat('EEEE d MMMM').format(one.date)} is '
                'cancelled, and the money is back in the wallet.',
          _ =>
            'The ${lunches.length} lunches for those days are cancelled, and '
                'the money is back in the wallet.',
        },
      ].join(' '),
      link: 'leave:$requestId',
    );
  }

  /// What an approved request has set in motion, for whoever asked. True at the
  /// moment it is read: a child who comes in after all is not called excused.
  String? effectOf(LeaveRequest r) {
    switch (directory.person(r.personId)) {
      case Student s:
        final days = r.schoolDays;
        final came = attendance.daysInSchool(s.id, r.from, r.to).length;
        final those = days == 1 ? 'that day' : 'those days';
        return switch (came) {
          0 => '${s.firstName} is marked as excused for $those.',
          _ when came < days =>
            '${s.firstName} is marked as excused, except on '
                '${came == 1 ? 'the day' : 'the $came days'} they came in.',
          _ =>
            '${s.firstName} came in $those, so the register still has them in '
                'school.',
        };
      case Staff s
          when !r.to.isBefore(dayOf(now)) &&
              timetable.covers.any(
                (c) => c.absentTeacherId == s.id && r.covers(c.date),
              ):
        return 'Your lessons are listed for cover.';
      case _:
        return null;
    }
  }

  void withdraw(String requestId) {
    if (request(requestId)?.status != LeaveStatus.pending) return;
    commit(
      () => _requests = _requests.where((r) => r.id != requestId).toList(),
    );
    inbox.withdraw(requestId);
  }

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
