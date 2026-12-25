import 'dart:math';

import 'package:intl/intl.dart';

import '../models/models.dart';
import 'attendance_store.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';
import 'timetable_store.dart';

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
    required List<HealthVisit> visits,
    required List<Ticket> tickets,
  }) : _visitors = [...visitors],
       _passes = [...passes],
       _visits = [...visits],
       _tickets = [...tickets];

  final DirectoryStore directory;
  final InboxStore inbox;
  final AttendanceStore attendance;
  final _random = Random();

  List<Visitor> _visitors;
  List<GatePass> _passes;
  List<HealthVisit> _visits;
  List<Ticket> _tickets;

  /// Students who left during the day and came in again.
  List<SchoolReturn> _returns = [];

  String get _desk => directory.firstWithRole(Role.frontDesk).id;

  /// Whoever answers requests: the principal and the front desk.
  Set<String> get _office => {directory.firstWithRole(Role.admin).id, _desk};

  String _leadOf(String studentId) => directory.homeroomTeacherOf(studentId).id;

  /// `today`, `tomorrow`, `on Thursday`, `on 2 April`.
  String _day(DateTime t) => switch (daysBetween(now, t)) {
    0 => 'today',
    1 => 'tomorrow',
    > 1 && < 7 => 'on ${DateFormat('EEEE').format(t)}',
    _ => 'on ${DateFormat('d MMMM').format(t)}',
  };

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
    final day = _day(pickupAt), time = clockTime(pickupAt);
    inbox
      ..notify(
        [_desk, _leadOf(studentId)],
        kind: AlertKind.visitor,
        title: 'Early pickup for ${directory.nameOf(studentId)}',
        body: '$pickupBy ($relation) is collecting $day at $time. $reason',
        link: 'passes:${p.id}',
        about: p.id,
      )
      ..notify(
        [studentId],
        kind: AlertKind.visitor,
        title: 'You are leaving early $day',
        body: '$pickupBy ($relation) is collecting you at $time. $reason',
        link: 'gatePass:${p.id}',
        about: p.id,
      );
    return p;
  }

  /// Calls a pickup off. Its news is taken back, and whoever had already read
  /// it hears that it is off.
  void cancelPass(String passId) {
    final p = pass(passId);
    if (p == null || p.state != PassState.active) return;
    commit(
      () => _passes = replaceWhere(
        _passes,
        (p) => p.id == passId,
        (p) => p.copyWith(state: PassState.cancelled),
      ),
    );
    final day = _day(p.pickupAt);
    for (final id in inbox.withdraw(passId)) {
      final own = id == p.studentId;
      inbox.notify(
        [id],
        kind: AlertKind.visitor,
        title: own
            ? 'You are not leaving early $day'
            : 'Pickup cancelled for ${directory.nameOf(p.studentId)}',
        body: own
            ? '${directory.nameOf(p.createdBy)} cancelled the pickup at '
                  '${clockTime(p.pickupAt)}.'
            : 'Nobody is collecting $day at ${clockTime(p.pickupAt)} any more.',
        link: own ? 'gatePass:$passId' : 'passes:$passId',
      );
    }
  }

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
    inbox.withdraw(passId);
    _tellFamilyAndLead(
      p.studentId,
      kind: AlertKind.visitor,
      what: 'has left school',
      body: 'Collected by ${p.pickupBy} (${p.relation}).',
      link: 'gatePass:$passId',
    );
  }

  /// Tells a student's family and their class teacher where they are, or only
  /// some of them. "Leo has left school".
  void _tellFamilyAndLead(
    String studentId, {
    required AlertKind kind,
    required String what,
    required String body,
    required String link,
    String? about,
    Set<String>? only,
  }) {
    final student = directory.student(studentId);
    for (final (ids, page) in [
      (student.guardianIds, link),
      ([_leadOf(studentId)], 'studentProfile:$studentId'),
    ]) {
      inbox.notify(
        ids.where((id) => only?.contains(id) ?? true),
        kind: kind,
        title: '${student.firstName} $what',
        body: body,
        link: page,
        about: about,
      );
    }
  }

  // Coming in ----------------------------------------------------------------

  /// The last the front desk saw of a student on a day, or null when it saw
  /// nothing. [StudentWhereabouts] adds what the buses and the register know.
  Whereabouts? lastSeen(String studentId, DateTime date) {
    bool on(DateTime? at) => at != null && sameDay(at, date);
    final visit = healthVisits(studentId: studentId)
        .where((v) => on(v.at))
        .firstOrNull;
    // Of two things in the same minute, the one further down came later.
    final last =
        <Whereabouts>[
          if (attendance.arrivalOf(studentId, date) case final late?)
            InSchool(late.at),
          if (visit != null)
            switch (visit.outcome) {
              CareOutcome.resting => InSickBay(visit),
              CareOutcome.sentHome => SentHome(visit),
              CareOutcome.backToClass => InSchool(
                visit.outcomeAt,
                InSickBay(visit),
              ),
            },
          for (final p in _passes)
            if (p.studentId == studentId && on(p.usedAt)) Collected(p),
        ].fold<Whereabouts?>(
          null,
          (last, next) =>
              last != null && next.at!.isBefore(last.at!) ? last : next,
        );
    final back = returnsOn(date)
        .where((r) => r.studentId == studentId)
        .firstOrNull;
    return back == null || last == null || back.at.isBefore(last.at!)
        ? last
        : InSchool(back.at, last);
  }

  // Late arrivals are kept with the registers, which start from them.

  List<LateArrival> latesOn(DateTime date) => attendance.latesOn(date);

  /// Logs a student who has just come in after the bell. One who had left today
  /// is not late, but back.
  void logLate(String studentId, String reason) =>
      switch (lastSeen(studentId, now)) {
        Collected() || SentHome() => _logReturn(studentId),
        _ => commit(() => attendance.logLate(studentId, reason)),
      };

  /// Takes a late arrival off the log when it was a mistake.
  void undoLate(String arrivalId) =>
      commit(() => attendance.undoLate(arrivalId));

  /// Those who came in again after leaving, newest first.
  List<SchoolReturn> returnsOn(DateTime date) =>
      _returns.where((r) => sameDay(r.at, date)).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  void _logReturn(String studentId) {
    final r = SchoolReturn(id: newId('back'), studentId: studentId, at: now);
    commit(() => _returns = [r, ..._returns]);
    _tellFamilyAndLead(
      studentId,
      kind: AlertKind.attendance,
      what: 'is back in school',
      body: 'Came in at ${clockTime(r.at)}.',
      link: 'attendance:$studentId',
      about: r.id,
    );
  }

  /// Takes a return off the log when it was a mistake. The student is gone
  /// again, and whoever had read otherwise is told.
  void undoReturn(String returnId) {
    final r = _returns.where((r) => r.id == returnId).firstOrNull;
    if (r == null) return;
    commit(() => _returns = _returns.where((r) => r.id != returnId).toList());
    _tellFamilyAndLead(
      r.studentId,
      kind: AlertKind.attendance,
      what: 'is not back in school',
      body: 'The front desk logged it by mistake.',
      link: 'attendance:${r.studentId}',
      only: inbox.withdraw(returnId),
    );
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
      about: v.id,
    );
    if (outcome == CareOutcome.sentHome) {
      _tellOutcome(v, only: {_leadOf(studentId)});
    }
  }

  /// Notes what became of a visit. The family hears about it, and the class
  /// teacher when the student goes home. Once they have been seen somewhere
  /// else, or the day is over, it only puts the record right.
  void updateOutcome(String visitId, CareOutcome outcome) {
    final v = _visits.where((v) => v.id == visitId).firstOrNull;
    if (v == null || v.outcome == outcome) return;
    final happensNow = switch (lastSeen(v.studentId, now)) {
      // There is no class to go back to after the last bell.
      _
          when outcome == CareOutcome.backToClass &&
              clock.minuteOfDay >= TimetableStore.dayEnd =>
        false,
      InSickBay(:final visit) ||
      SentHome(:final visit) ||
      InSchool(from: InSickBay(:final visit)) => visit.id == visitId,
      _ => false,
    };
    final after = v.copyWith(
      outcome: outcome,
      outcomeAt: happensNow ? now : null,
    );
    commit(
      () =>
          _visits = replaceWhere(_visits, (v) => v.id == visitId, (_) => after),
    );
    if (!happensNow) return;
    final lead = _leadOf(v.studentId);
    // What a teacher has read, or was told since, must not stay wrong.
    final leadKnows = inbox
        .forPerson(lead)
        .any(
          (a) =>
              a.about == visitId &&
              (a.read || v.outcome != CareOutcome.sentHome),
        );
    // Only the last word counts, also after a slip of the finger.
    inbox.withdraw(visitId);
    _tellOutcome(
      after,
      only: {
        ...directory.student(v.studentId).guardianIds,
        if (leadKnows || outcome == CareOutcome.sentHome) lead,
      },
    );
  }

  void _tellOutcome(HealthVisit v, {required Set<String> only}) =>
      _tellFamilyAndLead(
        v.studentId,
        kind: AlertKind.health,
        what: switch (v.outcome) {
          CareOutcome.sentHome => 'is going home',
          CareOutcome.backToClass => 'is back in class',
          CareOutcome.resting => 'is resting in the sick bay',
        },
        body: '${v.complaint}, seen in the sick bay at ${clockTime(v.at)}.',
        link: 'health:${v.studentId}',
        about: v.id,
        only: only,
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
      _office..remove(raisedBy),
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
      // Until someone in the office has answered, it is for all of them.
      others.isEmpty ? (_office..remove(authorId)) : others,
      kind: AlertKind.help,
      title: '${directory.nameOf(authorId)} replied',
      body: text,
      link: 'helpdesk:$ticketId',
    );
  }

  /// Moves a request along. Whoever sent it hears how it is going, and the
  /// office hears when they send it back.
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
    if (t.raisedBy == by) {
      if (status != TicketStatus.open) return;
      inbox.notify(
        _office..remove(by),
        kind: AlertKind.help,
        title: 'Still not right: ${t.title}',
        body: '${directory.nameOf(by)} opened the request again.',
        link: 'helpdesk:$ticketId',
      );
      return;
    }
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
    'visits': [for (final v in _visits) v.toJson()],
    'returns': [for (final r in _returns) r.toJson()],
    'tickets': [for (final t in _tickets) t.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _visitors = json.list('visitors', Visitor.fromJson);
    _passes = json.list('passes', GatePass.fromJson);
    _visits = json.list('visits', HealthVisit.fromJson);
    _returns = json.list('returns', SchoolReturn.fromJson);
    _tickets = json.list('tickets', Ticket.fromJson);
  });
}
