import 'academics.dart';
import 'json.dart';

enum LeaveStatus { pending, approved, declined }

enum LeaveKind {
  sick('Sick'),
  family('Family'),
  medical('Appointment'),
  personal('Personal'),
  other('Other');

  const LeaveKind(this.label);
  final String label;
}

/// Time off for a student (asked for by a parent) or a member of staff.
final class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.personId,
    required this.requestedBy,
    required this.approverId,
    required this.kind,
    required this.from,
    required this.to,
    required this.reason,
    required this.requestedAt,
    this.status = LeaveStatus.pending,
    this.reply = '',
    this.decidedAt,
    this.backOn,
    this.knownTo = const {},
  });

  final String id;

  /// Who will be away.
  final String personId;
  final String requestedBy;

  /// Who it waits with or, once it is decided, who decided it.
  final String approverId;
  final LeaveKind kind;
  final DateTime from;
  final DateTime to;
  final String reason;
  final DateTime requestedAt;
  final LeaveStatus status;
  final String reply;
  final DateTime? decidedAt;

  /// The first day back, when the leave was cut short.
  final DateTime? backOn;

  /// Who it has waited with before and knows of it. It is no news to them if it
  /// comes back.
  final Set<String> knownTo;

  /// The last school day away. It is before [from] for someone who was back the
  /// same day.
  DateTime get until {
    final back = backOn;
    if (back == null) return dayOf(to);
    var day = addDays(back, -1);
    while (!isSchoolDay(day)) {
      day = addDays(day, -1);
    }
    return day;
  }

  /// School days covered, counting both ends.
  int get schoolDays {
    var n = 0;
    for (var d = dayOf(from); !d.isAfter(until); d = addDays(d, 1)) {
      if (isSchoolDay(d)) n++;
    }
    return n;
  }

  bool covers(DateTime date) =>
      !dayOf(date).isBefore(dayOf(from)) && !dayOf(date).isAfter(until);

  LeaveRequest decide(LeaveStatus status, String reply, DateTime at) =>
      _with(status: status, reply: reply, decidedAt: at);

  /// The same request, waiting with someone else. [known] is whether the one it
  /// waited with until now has read of it.
  LeaveRequest sendTo(String approverId, {required bool known}) => _with(
    approverId: approverId,
    knownTo: {...knownTo, if (known) this.approverId},
  );

  /// The same request, waiting for an answer again.
  LeaveRequest reopen() => _with(status: LeaveStatus.pending, reply: '');

  /// The same request, cut short.
  LeaveRequest comeBack(DateTime day) => _with(backOn: dayOf(day));

  LeaveRequest _with({
    String? approverId,
    LeaveStatus? status,
    String? reply,
    DateTime? decidedAt,
    DateTime? backOn,
    Set<String>? knownTo,
  }) => LeaveRequest(
    id: id,
    personId: personId,
    requestedBy: requestedBy,
    approverId: approverId ?? this.approverId,
    kind: kind,
    from: from,
    to: to,
    reason: reason,
    requestedAt: requestedAt,
    status: status ?? this.status,
    reply: reply ?? this.reply,
    decidedAt: status == LeaveStatus.pending
        ? null
        : decidedAt ?? this.decidedAt,
    backOn: backOn,
    knownTo: knownTo ?? this.knownTo,
  );

  Json toJson() => {
    'id': id,
    'personId': personId,
    'requestedBy': requestedBy,
    'approverId': approverId,
    'kind': kind.name,
    'from': from.toIso8601String(),
    'to': to.toIso8601String(),
    'reason': reason,
    'requestedAt': requestedAt.toIso8601String(),
    'status': status.name,
    'reply': reply,
    'decidedAt': decidedAt?.toIso8601String(),
    'backOn': backOn?.toIso8601String(),
    'knownTo': [...knownTo],
  };

  factory LeaveRequest.fromJson(Json j) => LeaveRequest(
    id: j.str('id'),
    personId: j.str('personId'),
    requestedBy: j.str('requestedBy'),
    approverId: j.str('approverId'),
    kind: LeaveKind.values.byName(j.str('kind')),
    from: j.date('from'),
    to: j.date('to'),
    reason: j.str('reason'),
    requestedAt: j.date('requestedAt'),
    status: LeaveStatus.values.byName(j.str('status')),
    reply: j.str('reply'),
    decidedAt: j.dateOr('decidedAt'),
    backOn: j.dateOr('backOn'),
    knownTo: j.strings('knownTo').toSet(),
  );
}

enum TicketStatus { open, working, solved }

enum TicketArea {
  building('Building'),
  technology('Technology'),
  transport('Transport'),
  academics('Academics'),
  safety('Safety'),
  other('Something else');

  const TicketArea(this.label);
  final String label;
}

final class TicketReply {
  const TicketReply({
    required this.authorId,
    required this.text,
    required this.at,
  });

  final String authorId;
  final String text;
  final DateTime at;

  Json toJson() => {
    'authorId': authorId,
    'text': text,
    'at': at.toIso8601String(),
  };

  factory TicketReply.fromJson(Json j) => TicketReply(
    authorId: j.str('authorId'),
    text: j.str('text'),
    at: j.date('at'),
  );
}

/// A request or complaint sent to the school office.
final class Ticket {
  const Ticket({
    required this.id,
    required this.title,
    required this.details,
    required this.area,
    required this.raisedBy,
    required this.raisedAt,
    this.status = TicketStatus.open,
    this.replies = const [],
  });

  final String id;
  final String title;
  final String details;
  final TicketArea area;
  final String raisedBy;
  final DateTime raisedAt;
  final TicketStatus status;
  final List<TicketReply> replies;

  Ticket copyWith({TicketStatus? status, List<TicketReply>? replies}) => Ticket(
    id: id,
    title: title,
    details: details,
    area: area,
    raisedBy: raisedBy,
    raisedAt: raisedAt,
    status: status ?? this.status,
    replies: replies ?? this.replies,
  );

  Json toJson() => {
    'id': id,
    'title': title,
    'details': details,
    'area': area.name,
    'raisedBy': raisedBy,
    'raisedAt': raisedAt.toIso8601String(),
    'status': status.name,
    'replies': [for (final r in replies) r.toJson()],
  };

  factory Ticket.fromJson(Json j) => Ticket(
    id: j.str('id'),
    title: j.str('title'),
    details: j.str('details'),
    area: TicketArea.values.byName(j.str('area')),
    raisedBy: j.str('raisedBy'),
    raisedAt: j.date('raisedAt'),
    status: TicketStatus.values.byName(j.str('status')),
    replies: j.list('replies', TicketReply.fromJson),
  );
}

final class Visitor {
  const Visitor({
    required this.id,
    required this.name,
    required this.phone,
    required this.purpose,
    required this.hostId,
    required this.badge,
    required this.arrivedAt,
    this.leftAt,
  });

  final String id;
  final String name;
  final String phone;
  final String purpose;

  /// The member of staff being visited.
  final String hostId;
  final int badge;
  final DateTime arrivedAt;
  final DateTime? leftAt;

  bool get isInside => leftAt == null;

  Visitor leave(DateTime at) => Visitor(
    id: id,
    name: name,
    phone: phone,
    purpose: purpose,
    hostId: hostId,
    badge: badge,
    arrivedAt: arrivedAt,
    leftAt: at,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'purpose': purpose,
    'hostId': hostId,
    'badge': badge,
    'arrivedAt': arrivedAt.toIso8601String(),
    'leftAt': leftAt?.toIso8601String(),
  };

  factory Visitor.fromJson(Json j) => Visitor(
    id: j.str('id'),
    name: j.str('name'),
    phone: j.str('phone'),
    purpose: j.str('purpose'),
    hostId: j.str('hostId'),
    badge: j.integer('badge'),
    arrivedAt: j.date('arrivedAt'),
    leftAt: j.dateOr('leftAt'),
  );
}

enum PassState { active, used, cancelled }

/// Permission for someone to collect a student early.
final class GatePass {
  const GatePass({
    required this.id,
    required this.code,
    required this.studentId,
    required this.createdBy,
    required this.pickupBy,
    required this.relation,
    required this.pickupAt,
    required this.reason,
    this.state = PassState.active,
    this.usedAt,
  });

  final String id;

  /// Six digits, checked at the gate. Also encoded in the QR code.
  final String code;
  final String studentId;
  final String createdBy;
  final String pickupBy;
  final String relation;
  final DateTime pickupAt;
  final String reason;
  final PassState state;
  final DateTime? usedAt;

  GatePass copyWith({PassState? state, DateTime? usedAt}) => GatePass(
    id: id,
    code: code,
    studentId: studentId,
    createdBy: createdBy,
    pickupBy: pickupBy,
    relation: relation,
    pickupAt: pickupAt,
    reason: reason,
    state: state ?? this.state,
    usedAt: usedAt ?? this.usedAt,
  );

  Json toJson() => {
    'id': id,
    'code': code,
    'studentId': studentId,
    'createdBy': createdBy,
    'pickupBy': pickupBy,
    'relation': relation,
    'pickupAt': pickupAt.toIso8601String(),
    'reason': reason,
    'state': state.name,
    'usedAt': usedAt?.toIso8601String(),
  };

  factory GatePass.fromJson(Json j) => GatePass(
    id: j.str('id'),
    code: j.str('code'),
    studentId: j.str('studentId'),
    createdBy: j.str('createdBy'),
    pickupBy: j.str('pickupBy'),
    relation: j.str('relation'),
    pickupAt: j.date('pickupAt'),
    reason: j.str('reason'),
    state: PassState.values.byName(j.str('state')),
    usedAt: j.dateOr('usedAt'),
  );
}

final class LateArrival {
  const LateArrival({
    required this.id,
    required this.studentId,
    required this.at,
    required this.reason,
    this.replaced,
  });

  final String id;
  final String studentId;
  final DateTime at;
  final String reason;

  /// What the register said before, if it had been taken.
  final AttendanceMark? replaced;

  Json toJson() => {
    'id': id,
    'studentId': studentId,
    'at': at.toIso8601String(),
    'reason': reason,
    'replaced': replaced?.name,
  };

  factory LateArrival.fromJson(Json j) => LateArrival(
    id: j.str('id'),
    studentId: j.str('studentId'),
    at: j.date('at'),
    reason: j.str('reason'),
    replaced: AttendanceMark.values.asNameMap()[j.strOr('replaced')],
  );
}

/// A student who had left during the day, and came in again.
final class SchoolReturn {
  const SchoolReturn({
    required this.id,
    required this.studentId,
    required this.at,
  });

  final String id;
  final String studentId;
  final DateTime at;

  Json toJson() => {
    'id': id,
    'studentId': studentId,
    'at': at.toIso8601String(),
  };

  factory SchoolReturn.fromJson(Json j) => SchoolReturn(
    id: j.str('id'),
    studentId: j.str('studentId'),
    at: j.date('at'),
  );
}

enum CareOutcome {
  backToClass('Back to class'),
  resting('Resting'),
  sentHome('Sent home');

  const CareOutcome(this.label);
  final String label;
}

final class HealthVisit {
  const HealthVisit({
    required this.id,
    required this.studentId,
    required this.at,
    required this.complaint,
    required this.care,
    required this.outcome,
    DateTime? outcomeAt,
  }) : outcomeAt = outcomeAt ?? at;

  final String id;
  final String studentId;

  /// When they came to the sick bay.
  final DateTime at;
  final String complaint;
  final String care;
  final CareOutcome outcome;

  /// Since when the [outcome] holds, as far as anyone noted it.
  final DateTime outcomeAt;

  HealthVisit copyWith({CareOutcome? outcome, DateTime? outcomeAt}) =>
      HealthVisit(
        id: id,
        studentId: studentId,
        at: at,
        complaint: complaint,
        care: care,
        outcome: outcome ?? this.outcome,
        outcomeAt: outcomeAt ?? this.outcomeAt,
      );

  Json toJson() => {
    'id': id,
    'studentId': studentId,
    'at': at.toIso8601String(),
    'complaint': complaint,
    'care': care,
    'outcome': outcome.name,
    'outcomeAt': outcomeAt.toIso8601String(),
  };

  factory HealthVisit.fromJson(Json j) => HealthVisit(
    id: j.str('id'),
    studentId: j.str('studentId'),
    at: j.date('at'),
    complaint: j.str('complaint'),
    care: j.str('care'),
    outcome: CareOutcome.values.byName(j.str('outcome')),
    outcomeAt: j.dateOr('outcomeAt'),
  );
}

enum AdmissionStage {
  enquiry('Enquiry'),
  applied('Applied'),
  interview('Interview'),
  offered('Offered'),
  enrolled('Enrolled');

  const AdmissionStage(this.label);
  final String label;
}

final class Applicant {
  const Applicant({
    required this.id,
    required this.name,
    required this.grade,
    required this.guardianName,
    required this.phone,
    required this.enquiredOn,
    this.stage = AdmissionStage.enquiry,
    this.note = '',
  });

  final String id;
  final String name;
  final int grade;
  final String guardianName;
  final String phone;
  final DateTime enquiredOn;
  final AdmissionStage stage;
  final String note;

  Applicant copyWith({AdmissionStage? stage, String? note}) => Applicant(
    id: id,
    name: name,
    grade: grade,
    guardianName: guardianName,
    phone: phone,
    enquiredOn: enquiredOn,
    stage: stage ?? this.stage,
    note: note ?? this.note,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'grade': grade,
    'guardianName': guardianName,
    'phone': phone,
    'enquiredOn': enquiredOn.toIso8601String(),
    'stage': stage.name,
    'note': note,
  };

  factory Applicant.fromJson(Json j) => Applicant(
    id: j.str('id'),
    name: j.str('name'),
    grade: j.integer('grade'),
    guardianName: j.str('guardianName'),
    phone: j.str('phone'),
    enquiredOn: j.date('enquiredOn'),
    stage: AdmissionStage.values.byName(j.str('stage')),
    note: j.str('note'),
  );
}

/// One bookable parent-teacher slot.
final class MeetingSlot {
  const MeetingSlot({
    required this.id,
    required this.teacherId,
    required this.startsAt,
    this.minutes = 10,
    this.guardianId,
    this.studentId,
    this.topic = '',
  });

  final String id;
  final String teacherId;
  final DateTime startsAt;
  final int minutes;
  final String? guardianId;
  final String? studentId;
  final String topic;

  bool get isBooked => guardianId != null;
  DateTime get endsAt => startsAt.add(Duration(minutes: minutes));

  /// Whether nobody could be at both.
  bool overlaps(MeetingSlot other) =>
      startsAt.isBefore(other.endsAt) && other.startsAt.isBefore(endsAt);

  MeetingSlot book(String guardianId, String studentId, String topic) =>
      MeetingSlot(
        id: id,
        teacherId: teacherId,
        startsAt: startsAt,
        minutes: minutes,
        guardianId: guardianId,
        studentId: studentId,
        topic: topic,
      );

  MeetingSlot free() => MeetingSlot(
    id: id,
    teacherId: teacherId,
    startsAt: startsAt,
    minutes: minutes,
  );

  Json toJson() => {
    'id': id,
    'teacherId': teacherId,
    'startsAt': startsAt.toIso8601String(),
    'minutes': minutes,
    'guardianId': guardianId,
    'studentId': studentId,
    'topic': topic,
  };

  factory MeetingSlot.fromJson(Json j) => MeetingSlot(
    id: j.str('id'),
    teacherId: j.str('teacherId'),
    startsAt: j.date('startsAt'),
    minutes: j.integer('minutes'),
    guardianId: j.strOr('guardianId'),
    studentId: j.strOr('studentId'),
    topic: j.str('topic'),
  );
}

/// A parent's signed answer to a consent form.
final class Consent {
  const Consent({
    required this.studentId,
    required this.signedBy,
    required this.agreed,
    required this.signedAt,
    required this.signature,
  });

  final String studentId;
  final String signedBy;
  final bool agreed;
  final DateTime signedAt;

  /// Signature strokes; each is x, y pairs as fractions of the pad width.
  final List<List<double>> signature;

  Json toJson() => {
    'studentId': studentId,
    'signedBy': signedBy,
    'agreed': agreed,
    'signedAt': signedAt.toIso8601String(),
    'signature': [
      for (final stroke in signature)
        [for (final v in stroke) double.parse(v.toStringAsFixed(4))],
    ],
  };

  factory Consent.fromJson(Json j) => Consent(
    studentId: j.str('studentId'),
    signedBy: j.str('signedBy'),
    agreed: j.flag('agreed'),
    signedAt: j.date('signedAt'),
    signature: [
      for (final stroke in (j['signature'] as List<Object?>?) ?? const [])
        [for (final v in stroke! as List<Object?>) (v! as num).toDouble()],
    ],
  );
}

final class ConsentForm {
  const ConsentForm({
    required this.id,
    required this.title,
    required this.details,
    required this.classIds,
    required this.dueOn,
    required this.createdBy,
    this.answers = const [],
  });

  final String id;
  final String title;
  final String details;
  final List<String> classIds;
  final DateTime dueOn;
  final String createdBy;
  final List<Consent> answers;

  Consent? answerFor(String studentId) {
    for (final a in answers) {
      if (a.studentId == studentId) return a;
    }
    return null;
  }

  ConsentForm copyWith({List<Consent>? answers}) => ConsentForm(
    id: id,
    title: title,
    details: details,
    classIds: classIds,
    dueOn: dueOn,
    createdBy: createdBy,
    answers: answers ?? this.answers,
  );

  Json toJson() => {
    'id': id,
    'title': title,
    'details': details,
    'classIds': classIds,
    'dueOn': dueOn.toIso8601String(),
    'createdBy': createdBy,
    'answers': [for (final a in answers) a.toJson()],
  };

  factory ConsentForm.fromJson(Json j) => ConsentForm(
    id: j.str('id'),
    title: j.str('title'),
    details: j.str('details'),
    classIds: j.strings('classIds'),
    dueOn: j.date('dueOn'),
    createdBy: j.str('createdBy'),
    answers: j.list('answers', Consent.fromJson),
  );
}
