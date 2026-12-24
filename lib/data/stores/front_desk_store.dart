import 'dart:math';

import '../models/models.dart';
import 'attendance_store.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// The front office: visitors, gate passes, late arrivals, the sick bay and
/// requests sent to the office.
class FrontDeskStore extends SchoolStore {
  FrontDeskStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required this.attendance,
    required List<Visitor> visitors,
    required List<GatePass> passes,
    required List<LateArrival> lates,
    required List<HealthVisit> visits,
    required List<Ticket> tickets,
  }) : _visitors = [...visitors],
       _passes = [...passes],
       _lates = [...lates],
       _visits = [...visits],
       _tickets = [...tickets];

  final DirectoryStore directory;
  final InboxStore inbox;
  final AttendanceStore attendance;
  final _random = Random();

  List<Visitor> _visitors;
  List<GatePass> _passes;
  List<LateArrival> _lates;
  List<HealthVisit> _visits;
  List<Ticket> _tickets;

  String get _desk => directory.firstWithRole(Role.frontDesk).id;

  // Visitors -----------------------------------------------------------------

  /// Newest first.
  List<Visitor> get visitors =>
      [..._visitors]..sort((a, b) => b.arrivedAt.compareTo(a.arrivedAt));
  List<Visitor> get inside => visitors.where((v) => v.isInside).toList();
  List<Visitor> visitorsOn(DateTime date) =>
      visitors.where((v) => sameDay(v.arrivedAt, date)).toList();

  Visitor signIn({
    required String name,
    required String phone,
    required String purpose,
    required String hostId,
  }) {
    final taken = {for (final v in inside) v.badge};
    var badge = 1;
    while (taken.contains(badge)) {
      badge++;
    }
    final v = Visitor(
      id: newId('vis'),
      name: name,
      phone: phone,
      purpose: purpose,
      hostId: hostId,
      badge: badge,
      arrivedAt: now,
    );
    commit(() => _visitors = [v, ..._visitors]);
    inbox.notify(
      [hostId],
      kind: AlertKind.visitor,
      title: '$name is here to see you',
      body: '$purpose. Waiting at the front desk, badge $badge.',
    );
    return v;
  }

  void signOut(String visitorId) => commit(
    () => _visitors = replaceWhere(
      _visitors,
      (v) => v.id == visitorId && v.isInside,
      (v) => v.leave(now),
    ),
  );

  /// Puts back a visitor who was signed out by mistake, unless their badge has
  /// gone to someone else since.
  void undoSignOut(String visitorId) {
    final taken = {for (final v in inside) v.badge};
    commit(
      () => _visitors = replaceWhere(
        _visitors,
        (v) => v.id == visitorId && !v.isInside && !taken.contains(v.badge),
        (v) => Visitor(
          id: v.id,
          name: v.name,
          phone: v.phone,
          purpose: v.purpose,
          hostId: v.hostId,
          badge: v.badge,
          arrivedAt: v.arrivedAt,
        ),
      ),
    );
  }

  // Gate passes --------------------------------------------------------------

  /// Active first, then by pickup time.
  List<GatePass> passes({String? studentId, String? createdBy}) =>
      _passes
          .where(
            (p) =>
                (studentId == null || p.studentId == studentId) &&
                (createdBy == null || p.createdBy == createdBy),
          )
          .toList()
        ..sort((a, b) {
          if (a.state != b.state) return a.state.index - b.state.index;
          return a.pickupAt.compareTo(b.pickupAt);
        });

  GatePass? pass(String id) => _passes.where((p) => p.id == id).firstOrNull;

  GatePass createPass({
    required String studentId,
    required String createdBy,
    required String pickupBy,
    required String relation,
    required DateTime pickupAt,
    required String reason,
  }) {
    String code;
    do {
      code = (100000 + _random.nextInt(900000)).toString();
    } while (_passes.any((p) => p.code == code));
    final p = GatePass(
      id: newId('pass'),
      code: code,
      studentId: studentId,
      createdBy: createdBy,
      pickupBy: pickupBy,
      relation: relation,
      pickupAt: pickupAt,
      reason: reason,
    );
    commit(() => _passes = [p, ..._passes]);
    inbox.notify(
      [_desk, directory.homeroomTeacherOf(studentId).id],
      kind: AlertKind.visitor,
      title: 'Early pickup for ${directory.nameOf(studentId)}',
      body: '$pickupBy ($relation) is collecting. $reason',
      link: 'passes:${p.id}',
    );
    return p;
  }

  void cancelPass(String passId) => commit(
    () => _passes = replaceWhere(
      _passes,
      (p) => p.id == passId && p.state == PassState.active,
      (p) => p.copyWith(state: PassState.cancelled),
    ),
  );

  /// Finds today's active pass for a six-digit code.
  GatePass? verify(String code) => _passes
      .where(
        (p) =>
            p.code == code.trim() &&
            p.state == PassState.active &&
            sameDay(p.pickupAt, now),
      )
      .firstOrNull;

  void release(String passId) {
    final p = pass(passId);
    if (p == null || p.state != PassState.active) return;
    commit(
      () => _passes = replaceWhere(
        _passes,
        (p) => p.id == passId,
        (p) => p.copyWith(state: PassState.used, usedAt: now),
      ),
    );
    final student = directory.student(p.studentId);
    inbox.notify(
      student.guardianIds,
      kind: AlertKind.visitor,
      title: '${student.firstName} has left school',
      body: 'Collected by ${p.pickupBy} (${p.relation}).',
      link: 'gatePass:$passId',
    );
  }

  // Late arrivals ------------------------------------------------------------

  List<LateArrival> latesOn(DateTime date) =>
      _lates.where((l) => sameDay(l.at, date)).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  /// Logs a late student and corrects the class register if it is open.
  void logLate(String studentId, String reason) {
    commit(
      () => _lates = [
        LateArrival(
          id: newId('late'),
          studentId: studentId,
          at: now,
          reason: reason,
        ),
        ..._lates,
      ],
    );
    final classId = directory.student(studentId).classId;
    if (attendance.register(classId, clock.today) != null) {
      attendance.setMark(
        studentId,
        clock.today,
        AttendanceMark.late,
        by: _desk,
      );
    } else {
      final student = directory.student(studentId);
      inbox.notify(
        student.guardianIds,
        kind: AlertKind.attendance,
        title: '${student.firstName} arrived late',
        body: reason,
        link: 'attendance:$studentId',
      );
    }
  }

  // Sick bay -----------------------------------------------------------------

  List<HealthVisit> healthVisits({String? studentId}) =>
      _visits
          .where((v) => studentId == null || v.studentId == studentId)
          .toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  void logHealthVisit({
    required String studentId,
    required String complaint,
    required String care,
    required CareOutcome outcome,
  }) {
    final v = HealthVisit(
      id: newId('hv'),
      studentId: studentId,
      at: now,
      complaint: complaint,
      care: care,
      outcome: outcome,
    );
    commit(() => _visits = [v, ..._visits]);
    final student = directory.student(studentId);
    inbox.notify(
      student.guardianIds,
      kind: AlertKind.health,
      title: '${student.firstName} visited the sick bay',
      body: '$complaint. $care ${outcome.label}.',
      link: 'health:$studentId',
    );
  }

  void updateOutcome(String visitId, CareOutcome outcome) => commit(
    () => _visits = replaceWhere(
      _visits,
      (v) => v.id == visitId,
      (v) => v.copyWith(outcome: outcome),
    ),
  );

  // Requests to the office ---------------------------------------------------

  /// Unsolved first, then newest.
  List<Ticket> tickets({String? raisedBy}) =>
      _tickets.where((t) => raisedBy == null || t.raisedBy == raisedBy).toList()
        ..sort((a, b) {
          if (a.status != b.status) return a.status.index - b.status.index;
          return b.raisedAt.compareTo(a.raisedAt);
        });

  Ticket? ticket(String id) => _tickets.where((t) => t.id == id).firstOrNull;

  int get openTickets =>
      _tickets.where((t) => t.status != TicketStatus.solved).length;

  Ticket raise({
    required String title,
    required String details,
    required TicketArea area,
    required String raisedBy,
  }) {
    final t = Ticket(
      id: newId('tic'),
      title: title,
      details: details,
      area: area,
      raisedBy: raisedBy,
      raisedAt: now,
    );
    commit(() => _tickets = [t, ..._tickets]);
    inbox.notify(
      [directory.firstWithRole(Role.admin).id, _desk]..remove(raisedBy),
      kind: AlertKind.help,
      title: 'New request: $title',
      body: 'From ${directory.nameOf(raisedBy)}. $details',
      link: 'helpdesk:${t.id}',
    );
    return t;
  }

  void replyTo(String ticketId, String authorId, String text) {
    final t = ticket(ticketId);
    if (t == null) return;
    commit(
      () => _tickets = replaceWhere(
        _tickets,
        (t) => t.id == ticketId,
        (t) => t.copyWith(
          replies: [
            ...t.replies,
            TicketReply(authorId: authorId, text: text, at: now),
          ],
        ),
      ),
    );
    final others = {t.raisedBy, for (final r in t.replies) r.authorId}
      ..remove(authorId);
    inbox.notify(
      others,
      kind: AlertKind.help,
      title: '${directory.nameOf(authorId)} replied',
      body: text,
      link: 'helpdesk:$ticketId',
    );
  }

  void setStatus(String ticketId, TicketStatus status, String by) {
    final t = ticket(ticketId);
    if (t == null || t.status == status) return;
    commit(
      () => _tickets = replaceWhere(
        _tickets,
        (t) => t.id == ticketId,
        (t) => t.copyWith(status: status),
      ),
    );
    if (t.raisedBy == by) return;
    inbox.notify(
      [t.raisedBy],
      kind: AlertKind.help,
      title: switch (status) {
        TicketStatus.open => 'Your request was reopened',
        TicketStatus.working => 'Someone is on it',
        TicketStatus.solved => 'Your request is solved',
      },
      body: t.title,
      link: 'helpdesk:$ticketId',
    );
  }

  @override
  String get key => 'frontDesk';

  @override
  Json toJson() => {
    'visitors': [for (final v in _visitors) v.toJson()],
    'passes': [for (final p in _passes) p.toJson()],
    'lates': [for (final l in _lates) l.toJson()],
    'visits': [for (final v in _visits) v.toJson()],
    'tickets': [for (final t in _tickets) t.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _visitors = json.list('visitors', Visitor.fromJson);
    _passes = json.list('passes', GatePass.fromJson);
    _lates = json.list('lates', LateArrival.fromJson);
    _visits = json.list('visits', HealthVisit.fromJson);
    _tickets = json.list('tickets', Ticket.fromJson);
  });
}
