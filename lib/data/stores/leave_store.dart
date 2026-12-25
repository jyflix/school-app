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
/// lessons. All of it follows when the answer changes, or when someone is back
/// early.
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
            (
              teacherId: r.personId,
              from: r.from,
              to: r.until,
              note: r.kind.label,
            ),
    ];
  }

  final DirectoryStore directory;
  final InboxStore inbox;
  final AttendanceStore attendance;
  final TimetableStore timetable;
  final CanteenStore canteen;

  List<LeaveRequest> _requests;

  /// Lunches that were cancelled for a day off. They are ordered again when the
  /// day is not off after all.
  List<MealOrder> _lunches = [];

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

  Iterable<LeaveRequest> _approvedOn(DateTime date) => _requests.where(
    (r) => r.status == LeaveStatus.approved && r.covers(date),
  );

  /// Staff with approved leave on a date.
  List<Staff> staffAway(DateTime date) => [
    for (final r in _approvedOn(date))
      if (directory.find(r.personId) case final Staff s when s.active) s,
  ];

  /// The approved leave someone has on a date.
  LeaveRequest? leaveOn(String personId, DateTime date) =>
      _approvedOn(date).where((r) => r.personId == personId).firstOrNull;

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
          if (_waitsWith(r) case final id when id != r.approverId)
            r.sendTo(id, known: inbox.unreadBy(r.id).isEmpty),
    ];
    if (moved.isEmpty) return;
    commit(() {
      for (final r in moved) {
        _requests = replaceWhere(_requests, (x) => x.id == r.id, (_) => r);
      }
    });
    for (final r in moved) {
      inbox.withdraw(r.id);
      if (!r.knownTo.contains(r.approverId)) _tellApprover(r);
    }
  }

  /// Whether the days off have started.
  bool hasBegun(LeaveRequest r) =>
      dayOf(r.from).isBefore(clock.today) ||
      (sameDay(r.from, clock.today) &&
          clock.minuteOfDay >= TimetableStore.dayStart);

  /// How many days back someone can ask for, to explain an absence.
  static const daysBack = 14;

  /// Whether a request can be approved, or declined, as it is now. A yes can
  /// become a no until the days off start; after that they can only end early. A
  /// no can become a yes for as long as those days could be asked for.
  bool canDecide(LeaveRequest r, {required bool approve}) => switch (r.status) {
    LeaveStatus.pending => true,
    LeaveStatus.approved => !approve && !hasBegun(r),
    LeaveStatus.declined =>
      approve && !r.to.isBefore(addDays(clock.today, -daysBack)),
  };

  /// Answers a request, or changes the answer it had.
  void decide(String requestId, {required bool approve, String reply = ''}) {
    final r = request(requestId)!;
    if (!canDecide(r, approve: approve)) return;
    final next = r.decide(
      approve ? LeaveStatus.approved : LeaveStatus.declined,
      reply,
      now,
    );
    final ordered = _put(next);
    final lunch = approve ? _cancelLunches(next) : ordered;
    inbox.markAbout(r.approverId, 'leave:$requestId');
    if (r.approverId == r.requestedBy) return;
    final approver = directory.nameOf(r.approverId);
    // Whoever has read the first answer is told that this one is another.
    final again = inbox.withdraw(_answer(r)).isEmpty ? '' : ' after all';
    inbox.notify(
      [r.requestedBy],
      kind: AlertKind.leave,
      title:
          '${_for(r, approve ? 'Leave approved' : 'Leave not approved')}$again',
      body: [
        if (reply.isNotEmpty)
          reply
        else if (approve) ...[
          if (directory.find(r.personId) is Staff) '$approver said yes.',
          ?effectOf(next),
        ] else
          'Message $approver to talk it over.',
        ?lunch,
      ].join(' '),
      link: 'leave:$requestId',
      about: _answer(r),
    );
  }

  static String _answer(LeaveRequest r) => '${r.id}/answer';

  /// Says whom a request is for, to someone who asked for another person.
  String _for(LeaveRequest r, String what) => r.requestedBy == r.personId
      ? what
      : '$what for ${directory.person(r.personId).firstName}';

  /// Whether an answer can be taken back as if it had never been given.
  bool canReopen(LeaveRequest r) =>
      r.status != LeaveStatus.pending && r.backOn == null;

  /// Takes back an answer that was given a moment ago, so that the request waits
  /// for one again.
  void reopen(String requestId) {
    final r = request(requestId);
    if (r == null || !canReopen(r)) return;
    final ordered = _put(r.reopen());
    inbox.notify(
      inbox.withdraw(_answer(r)),
      kind: AlertKind.leave,
      title: '${_for(r, 'Your request')} is waiting again',
      body: [
        '${directory.nameOf(r.approverId)} answered it by mistake and will get '
            'back to you.',
        ?ordered,
      ].join(' '),
      link: 'leave:$requestId',
      about: _answer(r),
    );
  }

  /// The days on which someone who is off now could be back before their leave
  /// ends. Today is one of them until school is over or, for a student, until
  /// they have been marked.
  List<DateTime> returnDays(LeaveRequest r) {
    if (r.status != LeaveStatus.approved || !hasBegun(r)) return const [];
    final today = clock.today;
    final tooLate =
        clock.minuteOfDay >= TimetableStore.dayEnd ||
        (directory.find(r.personId) is Student &&
            attendance.markFor(r.personId, today) != null);
    return [
      for (
        var d = tooLate ? addDays(today, 1) : today;
        !d.isAfter(r.until);
        d = addDays(d, 1)
      )
        if (isSchoolDay(d)) d,
    ];
  }

  /// Ends someone's leave early: [day] is their first day back, and the days
  /// before it stay as they were. [by] says so, and the other side is told.
  /// False when it is too late to be back that day.
  bool comeBack(String requestId, DateTime day, {required String by}) {
    final r = request(requestId);
    if (r == null || !returnDays(r).any((d) => sameDay(d, day))) return false;
    final person = directory.person(r.personId);
    final covered = hasCover(r, from: day);
    final ordered = _put(r.comeBack(day));
    final when = _date(day);
    final about = '${r.id}/back';
    inbox.withdraw(about);
    if (r.requestedBy != by) {
      inbox.notify(
        [r.requestedBy],
        kind: AlertKind.leave,
        title: person is Student
            ? '${person.firstName} is back on $when'
            : 'You are back on $when',
        body: [
          '${directory.nameOf(by)} ended the time off early.',
          if (covered) 'Your lessons from then on are yours again.',
          ?ordered,
        ].join(' '),
        link: 'leave:${r.id}',
        about: about,
      );
    }
    final approver = approverFor(person).id;
    if (approver != by && approver != r.requestedBy) {
      inbox.notify(
        [approver],
        kind: AlertKind.leave,
        title: '${directory.nameOf(person.id)} is back early',
        body: [
          'They are back on $when.',
          if (covered) 'Their lessons need no cover from then on.',
        ].join(' '),
        link: approver == r.approverId ? 'leave:${r.id}' : null,
        about: about,
      );
    }
    return true;
  }

  /// Whether any lesson from a day of someone's leave on is with a stand-in, or
  /// waiting for one.
  bool hasCover(LeaveRequest r, {required DateTime from}) =>
      timetable.covers.any(
        (c) =>
            c.absentTeacherId == r.personId &&
            r.covers(c.date) &&
            !c.date.isBefore(dayOf(from)),
      );

  /// `Tuesday 17 March`.
  static String _date(DateTime day) => DateFormat('EEEE d MMMM').format(day);

  /// Puts a request in place of what it was before. Returns what the family
  /// should know about lunch.
  String? _put(LeaveRequest next) {
    commit(
      () => _requests = replaceWhere(
        _requests,
        (r) => r.id == next.id,
        (_) => next,
      ),
    );
    return _follow(next);
  }

  /// Brings the register and lunch, or cover, in line with a request that has
  /// changed. Returns what the family should know about lunch.
  String? _follow(LeaveRequest r) {
    switch (directory.person(r.personId)) {
      case Student(:final id):
        for (
          var d = dayOf(r.from);
          !d.isAfter(dayOf(r.to));
          d = addDays(d, 1)
        ) {
          if (leaveOn(id, d) == null) {
            attendance.unexcuse(id, d);
          } else if (!attendance.isExcused(id, d)) {
            attendance.excuse(id, d, d);
          }
        }
        return _orderLunches(r);
      case Staff():
        // Not only teachers have lessons.
        timetable.realignCovers();
      case _:
        break;
    }
    return null;
  }

  /// Cancels the lunches of a student's days off, and says so for the family.
  String? _cancelLunches(LeaveRequest r) {
    final cancelled = canteen.cancelAhead(
      r.personId,
      // Someone who came in after all still eats.
      on: (day) =>
          r.covers(day) &&
          attendance.standing(r.personId, day) == AttendanceMark.excused,
    );
    if (cancelled.isEmpty) return null;
    commit(() => _lunches = [..._lunches, ...cancelled]);
    return '${_which(cancelled)} cancelled, and the money is back in the '
        'wallet.';
  }

  /// The lunches cancelled for a student's days off that they would still eat
  /// on days they are [inSchool] after all, the next one first. Each comes with
  /// why it cannot be ordered again, or null when it can.
  List<(MealOrder, String?)> _lunchesOff(
    String studentId,
    bool Function(DateTime day) inSchool,
  ) {
    final wanted = [
      for (final o in _lunches)
        if (o.studentId == studentId &&
            inSchool(o.date) &&
            !canteen.isOver(o.date) &&
            canteen.orderFor(studentId, o.date) == null)
          o,
    ]..sort((a, b) => a.date.compareTo(b.date));
    final lunches = <(MealOrder, String?)>[];
    var spent = 0;
    for (final o in wanted) {
      final problem = canteen.whyNot(
        studentId,
        o.date,
        o.dishIds,
        spent: spent,
      );
      if (problem == null) spent += o.total;
      lunches.add((o, problem));
    }
    return lunches;
  }

  /// What becomes of the lunches cancelled for someone's days off when they are
  /// in school from a day on after all. Null when there are none. [why] one
  /// cannot be ordered again is for the family only.
  String? lunchIfBack(
    LeaveRequest r, {
    required DateTime from,
    required bool why,
  }) => _lunchInWords(
    _lunchesOff(
      r.personId,
      (day) =>
          !day.isBefore(dayOf(from)) &&
          // Another request may cover the same day.
          _approvedOn(day)
              .every((x) => x.id == r.id || x.personId != r.personId),
    ),
    why: why,
  );

  /// Orders lunch again for days that are not off after all, and says so for the
  /// family.
  String? _orderLunches(LeaveRequest r) {
    bool inSchool(DateTime day) => leaveOn(r.personId, day) == null;
    final lunches = _lunchesOff(r.personId, inSchool);
    commit(
      () => _lunches = [
        for (final o in _lunches)
          if (o.studentId != r.personId || !inSchool(o.date)) o,
      ],
    );
    for (final (o, problem) in lunches) {
      if (problem == null) canteen.order(o.studentId, o.date, o.dishIds);
    }
    return _lunchInWords(lunches, why: true);
  }

  static String? _lunchInWords(
    List<(MealOrder, String?)> lunches, {
    required bool why,
  }) {
    if (lunches.isEmpty) return null;
    final again = [
      for (final (o, problem) in lunches)
        if (problem == null) o,
    ];
    final not = [
      for (final (o, problem) in lunches)
        if (problem != null) o,
    ];
    String days(List<MealOrder> of) =>
        inWords([for (final o in of) _date(o.date)]);
    return [
      if (not.isEmpty)
        '${_which(again)} ordered again.'
      else if (again.isEmpty)
        '${_which(not)} still cancelled.'
      else
        'Lunch is ordered again for ${days(again)}, but not for ${days(not)}.',
      if (why)
        for (final problem in {for (final (_, problem) in lunches) ?problem})
          '$problem.',
    ].join(' ');
  }

  static String _which(List<MealOrder> lunches) => switch (lunches) {
    [final one] => 'Lunch on ${_date(one.date)} is',
    _ => 'The ${lunches.length} lunches for those days are',
  };

  /// What an approved request has set in motion, for whoever asked. True at the
  /// moment it is read: a child who comes in after all is not called excused.
  String? effectOf(LeaveRequest r) {
    switch (directory.person(r.personId)) {
      case Student s:
        final days = r.schoolDays;
        if (days == 0) return null;
        final came = attendance.daysInSchool(s.id, r.from, r.until).length;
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
      case Staff _ when hasCover(r, from: now):
        return 'Your lessons are listed for cover.';
      case _:
        return null;
    }
  }

  void withdraw(String requestId) {
    if (request(requestId)?.status != LeaveStatus.pending) return;
    _remove(requestId);
    inbox.withdraw(requestId);
  }

  void _remove(String requestId) => commit(
    () => _requests = _requests.where((r) => r.id != requestId).toList(),
  );

  /// Whether approved leave can still be called off: until it starts.
  bool canCancel(LeaveRequest r) =>
      r.status == LeaveStatus.approved && !hasBegun(r);

  /// Calls approved leave off, for whoever asked for it.
  void cancel(String requestId) {
    final r = request(requestId);
    if (r == null || !canCancel(r)) return;
    _remove(requestId);
    _follow(r);
    final approver = approverFor(directory.person(r.personId)).id;
    if (approver == r.requestedBy) return;
    inbox.notify(
      [approver],
      kind: AlertKind.leave,
      title: '${directory.nameOf(r.personId)} will be in after all',
      body: sameDay(r.from, r.to)
          ? 'Their time off on ${_date(r.from)} is cancelled.'
          : 'Their time off from ${_date(r.from)} to ${_date(r.to)} is '
                'cancelled.',
    );
  }

  @override
  String get key => 'leave';

  @override
  Json toJson() => {
    'requests': [for (final r in _requests) r.toJson()],
    'lunches': [for (final o in _lunches) o.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _requests = json.list('requests', LeaveRequest.fromJson);
    _lunches = json.list('lunches', MealOrder.fromJson);
  });
}
