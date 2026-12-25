import 'json.dart';
import 'people.dart';

enum NoticeTopic { general, academics, events, sports, transport, urgent }

/// Who a notice, event or poll is for. Empty sets mean "everyone".
final class Audience {
  const Audience({this.roles = const {}, this.classIds = const {}});

  static const everyone = Audience();

  final Set<Role> roles;
  final Set<String> classIds;

  bool get isEveryone => roles.isEmpty && classIds.isEmpty;

  Json toJson() => {
    'roles': [for (final r in roles) r.name],
    'classIds': classIds.toList(),
  };

  factory Audience.fromJson(Json j) => Audience(
    roles: {for (final r in j.strings('roles')) Role.values.byName(r)},
    classIds: j.strings('classIds').toSet(),
  );
}

final class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.body,
    required this.authorId,
    required this.postedAt,
    this.topic = NoticeTopic.general,
    this.audience = Audience.everyone,
    this.pinned = false,
    this.readBy = const {},
  });

  final String id;
  final String title;
  final String body;
  final String authorId;
  final DateTime postedAt;
  final NoticeTopic topic;
  final Audience audience;
  final bool pinned;
  final Set<String> readBy;

  Notice copyWith({
    String? title,
    String? body,
    bool? pinned,
    Set<String>? readBy,
  }) => Notice(
    id: id,
    title: title ?? this.title,
    body: body ?? this.body,
    authorId: authorId,
    postedAt: postedAt,
    topic: topic,
    audience: audience,
    pinned: pinned ?? this.pinned,
    readBy: readBy ?? this.readBy,
  );

  Json toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'authorId': authorId,
    'postedAt': postedAt.toIso8601String(),
    'topic': topic.name,
    'audience': audience.toJson(),
    'pinned': pinned,
    'readBy': readBy.toList(),
  };

  factory Notice.fromJson(Json j) => Notice(
    id: j.str('id'),
    title: j.str('title'),
    body: j.str('body'),
    authorId: j.str('authorId'),
    postedAt: j.date('postedAt'),
    topic: NoticeTopic.values.byName(j.str('topic')),
    audience: Audience.fromJson(j.object('audience')),
    pinned: j.flag('pinned'),
    readBy: j.strings('readBy').toSet(),
  );
}

enum EventKind { academic, holiday, sports, arts, trip, meeting }

enum Rsvp { going, maybe, no }

final class SchoolEvent {
  const SchoolEvent({
    required this.id,
    required this.title,
    required this.about,
    required this.kind,
    required this.startsAt,
    required this.endsAt,
    required this.place,
    this.audience = Audience.everyone,
    this.allDay = false,
    this.asksReply = true,
    this.rsvps = const {},
    this.createdBy,
  });

  final String id;
  final String title;
  final String about;
  final EventKind kind;
  final DateTime startsAt;
  final DateTime endsAt;
  final String place;
  final Audience audience;
  final bool allDay;

  /// Whether people are asked if they are coming.
  final bool asksReply;

  /// Person id to reply.
  final Map<String, Rsvp> rsvps;
  final String? createdBy;

  int count(Rsvp reply) => rsvps.values.where((r) => r == reply).length;

  SchoolEvent copyWith({Map<String, Rsvp>? rsvps}) => SchoolEvent(
    id: id,
    title: title,
    about: about,
    kind: kind,
    startsAt: startsAt,
    endsAt: endsAt,
    place: place,
    audience: audience,
    allDay: allDay,
    asksReply: asksReply,
    rsvps: rsvps ?? this.rsvps,
    createdBy: createdBy,
  );

  Json toJson() => {
    'id': id,
    'title': title,
    'about': about,
    'kind': kind.name,
    'startsAt': startsAt.toIso8601String(),
    'endsAt': endsAt.toIso8601String(),
    'place': place,
    'audience': audience.toJson(),
    'allDay': allDay,
    'asksReply': asksReply,
    'rsvps': {for (final e in rsvps.entries) e.key: e.value.name},
    'createdBy': createdBy,
  };

  factory SchoolEvent.fromJson(Json j) => SchoolEvent(
    id: j.str('id'),
    title: j.str('title'),
    about: j.str('about'),
    kind: EventKind.values.byName(j.str('kind')),
    startsAt: j.date('startsAt'),
    endsAt: j.date('endsAt'),
    place: j.str('place'),
    audience: Audience.fromJson(j.object('audience')),
    allDay: j.flag('allDay'),
    asksReply: j.flag('asksReply'),
    rsvps: {
      for (final e in j.object('rsvps').entries)
        e.key: Rsvp.values.byName(e.value! as String),
    },
    createdBy: j.strOr('createdBy'),
  );
}

final class Poll {
  const Poll({
    required this.id,
    required this.question,
    required this.options,
    required this.authorId,
    required this.closesAt,
    this.audience = Audience.everyone,
    this.votes = const {},
  });

  final String id;
  final String question;
  final List<String> options;
  final String authorId;
  final DateTime closesAt;
  final Audience audience;

  /// Person id to option index.
  final Map<String, int> votes;

  int count(int option) => votes.values.where((v) => v == option).length;
  double share(int option) => votes.isEmpty ? 0 : count(option) / votes.length;

  Poll copyWith({Map<String, int>? votes, DateTime? closesAt}) => Poll(
    id: id,
    question: question,
    options: options,
    authorId: authorId,
    closesAt: closesAt ?? this.closesAt,
    audience: audience,
    votes: votes ?? this.votes,
  );

  Json toJson() => {
    'id': id,
    'question': question,
    'options': options,
    'authorId': authorId,
    'closesAt': closesAt.toIso8601String(),
    'audience': audience.toJson(),
    'votes': votes,
  };

  factory Poll.fromJson(Json j) => Poll(
    id: j.str('id'),
    question: j.str('question'),
    options: j.strings('options'),
    authorId: j.str('authorId'),
    closesAt: j.date('closesAt'),
    audience: Audience.fromJson(j.object('audience')),
    votes: {
      for (final e in j.object('votes').entries)
        e.key: (e.value! as num).toInt(),
    },
  );
}

final class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.sentAt,
  });

  final String id;
  final String senderId;
  final String text;
  final DateTime sentAt;

  Json toJson() => {
    'id': id,
    'senderId': senderId,
    'text': text,
    'sentAt': sentAt.toIso8601String(),
  };

  factory ChatMessage.fromJson(Json j) => ChatMessage(
    id: j.str('id'),
    senderId: j.str('senderId'),
    text: j.str('text'),
    sentAt: j.date('sentAt'),
  );
}

final class ChatThread {
  const ChatThread({
    required this.id,
    required this.memberIds,
    required this.messages,
    this.title,
    this.readAt = const {},
  });

  final String id;

  /// Whoever started it comes first.
  final List<String> memberIds;
  final List<ChatMessage> messages;

  /// Set for groups; one-to-one threads take the other person's name.
  final String? title;

  /// Person id to the time they last opened the thread.
  final Map<String, DateTime> readAt;

  bool get isGroup => title != null;
  ChatMessage? get last => messages.isEmpty ? null : messages.last;

  int unreadFor(String personId) {
    final seen = readAt[personId];
    return messages
        .where(
          (m) =>
              m.senderId != personId &&
              (seen == null || m.sentAt.isAfter(seen)),
        )
        .length;
  }

  ChatThread copyWith({
    List<ChatMessage>? messages,
    Map<String, DateTime>? readAt,
  }) => ChatThread(
    id: id,
    memberIds: memberIds,
    messages: messages ?? this.messages,
    title: title,
    readAt: readAt ?? this.readAt,
  );

  Json toJson() => {
    'id': id,
    'memberIds': memberIds,
    'messages': [for (final m in messages) m.toJson()],
    'title': title,
    'readAt': {
      for (final e in readAt.entries) e.key: e.value.toIso8601String(),
    },
  };

  factory ChatThread.fromJson(Json j) => ChatThread(
    id: j.str('id'),
    memberIds: j.strings('memberIds'),
    messages: j.list('messages', ChatMessage.fromJson),
    title: j.strOr('title'),
    readAt: {
      for (final e in j.object('readAt').entries)
        e.key: DateTime.parse(e.value! as String),
    },
  );
}

/// What a notification is about. Drives its icon and colour.
enum AlertKind {
  homework,
  grade,
  attendance,
  fee,
  bus,
  library,
  message,
  notice,
  leave,
  event,
  merit,
  visitor,
  health,
  help,
  urgent,
}

final class AppAlert {
  const AppAlert({
    required this.id,
    required this.personId,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    this.link,
    this.about,
    this.read = false,
    this.cleared = false,
  });

  final String id;
  final String personId;
  final AlertKind kind;
  final String title;
  final String body;
  final DateTime at;

  /// Where a tap goes, as `feature` or `feature:argument`.
  final String? link;

  /// The record this is about, such as a request or an award. If that is taken
  /// back, so is the notification.
  final String? about;
  final bool read;

  /// Taken off the list by the person, who has therefore seen it.
  final bool cleared;

  AppAlert copyWith({String? title, String? body, bool? read, bool? cleared}) =>
      AppAlert(
        id: id,
        personId: personId,
        kind: kind,
        title: title ?? this.title,
        body: body ?? this.body,
        at: at,
        link: link,
        about: about,
        read: read ?? this.read,
        cleared: cleared ?? this.cleared,
      );

  AppAlert markRead({bool cleared = false}) =>
      copyWith(read: true, cleared: cleared || this.cleared);

  Json toJson() => {
    'id': id,
    'personId': personId,
    'kind': kind.name,
    'title': title,
    'body': body,
    'at': at.toIso8601String(),
    'link': link,
    'about': about,
    'read': read,
    'cleared': cleared,
  };

  factory AppAlert.fromJson(Json j) => AppAlert(
    id: j.str('id'),
    personId: j.str('personId'),
    kind: AlertKind.values.byName(j.str('kind')),
    title: j.str('title'),
    body: j.str('body'),
    at: j.date('at'),
    link: j.strOr('link'),
    about: j.strOr('about'),
    read: j.flag('read'),
    cleared: j.flag('cleared'),
  );
}

final class Club {
  const Club({
    required this.id,
    required this.name,
    required this.about,
    required this.leadId,
    required this.weekday,
    required this.time,
    required this.place,
    required this.capacity,
    required this.memberIds,
    this.emblem = 'star',
  });

  final String id;
  final String name;
  final String about;
  final String leadId;
  final int weekday;

  /// Minutes after midnight.
  final int time;
  final String place;
  final int capacity;
  final Set<String> memberIds;

  /// Which picture is on the club's patch.
  final String emblem;

  bool get isFull => memberIds.length >= capacity;

  Club copyWith({Set<String>? memberIds, String? leadId}) => Club(
    id: id,
    name: name,
    about: about,
    leadId: leadId ?? this.leadId,
    weekday: weekday,
    time: time,
    place: place,
    capacity: capacity,
    memberIds: memberIds ?? this.memberIds,
    emblem: emblem,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'about': about,
    'leadId': leadId,
    'weekday': weekday,
    'time': time,
    'place': place,
    'capacity': capacity,
    'memberIds': memberIds.toList(),
    'emblem': emblem,
  };

  factory Club.fromJson(Json j) => Club(
    id: j.str('id'),
    name: j.str('name'),
    about: j.str('about'),
    leadId: j.str('leadId'),
    weekday: j.integer('weekday'),
    time: j.integer('time'),
    place: j.str('place'),
    capacity: j.integer('capacity'),
    memberIds: j.strings('memberIds').toSet(),
    emblem: j.str('emblem'),
  );
}

/// Points a member of staff gave a student. Negative for a setback.
final class Merit {
  const Merit({
    required this.id,
    required this.studentId,
    required this.givenBy,
    required this.points,
    required this.reason,
    required this.at,
  });

  final String id;
  final String studentId;
  final String givenBy;
  final int points;
  final String reason;
  final DateTime at;

  Json toJson() => {
    'id': id,
    'studentId': studentId,
    'givenBy': givenBy,
    'points': points,
    'reason': reason,
    'at': at.toIso8601String(),
  };

  factory Merit.fromJson(Json j) => Merit(
    id: j.str('id'),
    studentId: j.str('studentId'),
    givenBy: j.str('givenBy'),
    points: j.integer('points'),
    reason: j.str('reason'),
    at: j.date('at'),
  );
}

enum LostStatus { found, claimed }

final class LostItem {
  const LostItem({
    required this.id,
    required this.name,
    required this.place,
    required this.foundOn,
    this.details = '',
    this.status = LostStatus.found,
    this.claimedBy,
  });

  final String id;
  final String name;
  final String place;
  final DateTime foundOn;
  final String details;
  final LostStatus status;
  final String? claimedBy;

  LostItem claim(String personId) => LostItem(
    id: id,
    name: name,
    place: place,
    foundOn: foundOn,
    details: details,
    status: LostStatus.claimed,
    claimedBy: personId,
  );

  LostItem unclaim() => LostItem(
    id: id,
    name: name,
    place: place,
    foundOn: foundOn,
    details: details,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'place': place,
    'foundOn': foundOn.toIso8601String(),
    'details': details,
    'status': status.name,
    'claimedBy': claimedBy,
  };

  factory LostItem.fromJson(Json j) => LostItem(
    id: j.str('id'),
    name: j.str('name'),
    place: j.str('place'),
    foundOn: j.date('foundOn'),
    details: j.str('details'),
    status: LostStatus.values.byName(j.str('status')),
    claimedBy: j.strOr('claimedBy'),
  );
}
