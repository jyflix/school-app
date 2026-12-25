import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Notices, events, polls, clubs, and lost and found.
class CommunityStore extends SchoolStore {
  CommunityStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<Notice> notices,
    required List<SchoolEvent> events,
    required List<Poll> polls,
    required List<Club> clubs,
    required List<LostItem> lost,
  }) : _notices = [...notices],
       _events = [...events],
       _polls = [...polls],
       _clubs = [...clubs],
       _lost = [...lost];

  final DirectoryStore directory;
  final InboxStore inbox;

  List<Notice> _notices;
  List<SchoolEvent> _events;
  List<Poll> _polls;
  List<Club> _clubs;
  List<LostItem> _lost;

  // Notices ------------------------------------------------------------------

  Notice? notice(String id) => _notices.where((n) => n.id == id).firstOrNull;

  /// Notices a person can see: addressed to them, or written by them.
  /// Pinned first, then newest first.
  List<Notice> noticesFor(String personId) {
    final me = directory.person(personId);
    return _notices
        .where(
          (n) => n.authorId == personId || directory.inAudience(me, n.audience),
        )
        .toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.postedAt.compareTo(a.postedAt);
      });
  }

  int unreadNotices(String personId) =>
      noticesFor(personId)
          .where((n) => n.authorId != personId && !n.readBy.contains(personId))
          .length;

  Notice post({
    required String title,
    required String body,
    required String authorId,
    NoticeTopic topic = NoticeTopic.general,
    Audience audience = Audience.everyone,
    bool pinned = false,
  }) {
    final n = Notice(
      id: newId('note'),
      title: title,
      body: body,
      authorId: authorId,
      postedAt: now,
      topic: topic,
      audience: audience,
      pinned: pinned,
    );
    commit(() => _notices = [n, ..._notices]);
    inbox.notify(
      [
        for (final p in directory.reach(audience))
          if (p.id != authorId) p.id,
      ],
      kind: topic == NoticeTopic.urgent ? AlertKind.urgent : AlertKind.notice,
      title: title,
      body: body,
      link: 'notices:${n.id}',
      about: n.id,
    );
    return n;
  }

  void readNotice(String noticeId, String personId) {
    final n = notice(noticeId);
    if (n == null || n.readBy.contains(personId)) return;
    commit(
      () => _notices = replaceWhere(
        _notices,
        (n) => n.id == noticeId,
        (n) => n.copyWith(readBy: {...n.readBy, personId}),
      ),
    );
  }

  void setPinned(String noticeId, {required bool pinned}) => commit(
    () => _notices = replaceWhere(
      _notices,
      (n) => n.id == noticeId,
      (n) => n.copyWith(pinned: pinned),
    ),
  );

  /// Takes a notice down. Its author hears about it when someone else did.
  void removeNotice(String noticeId, {required String by}) {
    final n = notice(noticeId);
    if (n == null) return;
    commit(() => _notices = _notices.where((n) => n.id != noticeId).toList());
    inbox.withdraw(noticeId);
    if (n.authorId == by) return;
    inbox.notify(
      [n.authorId],
      kind: AlertKind.notice,
      title: 'Your notice was taken down',
      body: '${n.title}, by ${directory.nameOf(by)}.',
      link: 'notices',
    );
  }

  // Events -------------------------------------------------------------------

  SchoolEvent? event(String id) => _events.where((e) => e.id == id).firstOrNull;

  /// Events a person can see: meant for them, or added by them. Soonest first.
  List<SchoolEvent> eventsFor(String personId, {DateTime? from}) {
    final me = directory.person(personId);
    return _events
        .where(
          (e) =>
              e.createdBy == personId || directory.inAudience(me, e.audience),
        )
        .where((e) => from == null || !e.endsAt.isBefore(from))
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  List<SchoolEvent> eventsOn(String personId, DateTime date) =>
      eventsFor(personId).where((e) => e.covers(date)).toList();

  SchoolEvent createEvent({
    required String title,
    required String about,
    required EventKind kind,
    required DateTime startsAt,
    required DateTime endsAt,
    required String place,
    required String createdBy,
    bool allDay = false,
    bool asksReply = true,
    Audience audience = Audience.everyone,
  }) {
    final e = SchoolEvent(
      id: newId('ev'),
      title: title,
      about: about,
      kind: kind,
      startsAt: startsAt,
      endsAt: endsAt,
      place: place,
      audience: audience,
      allDay: allDay,
      asksReply: asksReply,
      createdBy: createdBy,
    );
    commit(() => _events = [..._events, e]);
    inbox.notify(
      [
        for (final p in directory.reach(audience))
          if (p.id != createdBy) p.id,
      ],
      kind: AlertKind.event,
      title: 'New event: $title',
      body: about,
      link: 'calendar:${e.id}',
      about: e.id,
    );
    return e;
  }

  void reply(String eventId, String personId, Rsvp? rsvp) => commit(
    () => _events = replaceWhere(_events, (e) => e.id == eventId, (e) {
      final next = {...e.rsvps};
      rsvp == null ? next.remove(personId) : next[personId] = rsvp;
      return e.copyWith(rsvps: next);
    }),
  );

  /// Takes an event off the calendar. Whoever knew of it hears that it is off.
  void removeEvent(String eventId, {required String by}) {
    final e = event(eventId);
    if (e == null) return;
    commit(() => _events = _events.where((e) => e.id != eventId).toList());
    final knew = {
      ...inbox.withdraw(eventId),
      ?e.createdBy,
      for (final MapEntry(:key, :value) in e.rsvps.entries)
        if (value != Rsvp.no) key,
    }..remove(by);
    if (e.endsAt.isBefore(now)) return;
    inbox.notify(
      knew,
      kind: AlertKind.event,
      title: '${e.title} is cancelled',
      body: '${directory.nameOf(by)} took it off the calendar.',
      link: 'calendar',
    );
  }

  // Polls --------------------------------------------------------------------

  /// Open polls first, then most recently closed.
  List<Poll> pollsFor(String personId) {
    final me = directory.person(personId);
    return _polls
        .where(
          (p) => p.authorId == personId || directory.inAudience(me, p.audience),
        )
        .toList()
      ..sort((a, b) => b.closesAt.compareTo(a.closesAt));
  }

  bool isOpen(Poll poll) => poll.closesAt.isAfter(now);

  void vote(String pollId, String personId, int option) => commit(
    () => _polls = replaceWhere(
      _polls,
      (p) => p.id == pollId && isOpen(p),
      (p) => p.copyWith(votes: {...p.votes, personId: option}),
    ),
  );

  Poll createPoll({
    required String question,
    required List<String> options,
    required String authorId,
    required DateTime closesAt,
    Audience audience = Audience.everyone,
  }) {
    final p = Poll(
      id: newId('poll'),
      question: question,
      options: options,
      authorId: authorId,
      closesAt: closesAt,
      audience: audience,
    );
    commit(() => _polls = [p, ..._polls]);
    inbox.notify(
      [
        for (final person in directory.reach(audience))
          if (person.id != authorId) person.id,
      ],
      kind: AlertKind.notice,
      title: 'New poll',
      body: question,
      link: 'polls',
    );
    return p;
  }

  // Clubs --------------------------------------------------------------------

  List<Club> get clubs => List.unmodifiable(_clubs);
  Club club(String id) => _clubs.firstWhere((c) => c.id == id);
  List<Club> clubsOf(String studentId) =>
      _clubs.where((c) => c.memberIds.contains(studentId)).toList();

  Club startClub({
    required String name,
    required String about,
    required String leadId,
    required int weekday,
    required int time,
    required String place,
    required int capacity,
    String emblem = 'star',
  }) {
    final c = Club(
      id: newId('club'),
      name: name,
      about: about,
      leadId: leadId,
      weekday: weekday,
      time: time,
      place: place,
      capacity: capacity,
      memberIds: const {},
      emblem: emblem,
    );
    commit(() => _clubs = [..._clubs, c]);
    return c;
  }

  /// Joins or leaves. Returns false when the club is full. A student hears about
  /// it when someone else, such as a parent, decided.
  bool toggleClub(String clubId, String studentId, {required String by}) {
    final c = club(clubId);
    final isMember = c.memberIds.contains(studentId);
    if (!isMember && c.isFull) return false;
    commit(
      () => _clubs = replaceWhere(
        _clubs,
        (c) => c.id == clubId,
        (c) => c.copyWith(
          memberIds: isMember
              ? ({...c.memberIds}..remove(studentId))
              : {...c.memberIds, studentId},
        ),
      ),
    );
    final about = '$clubId/$studentId';
    inbox.withdraw(about);
    if (!isMember) {
      inbox.notify(
        [c.leadId],
        kind: AlertKind.event,
        title: '${directory.nameOf(studentId)} joined ${c.name}',
        body: '${c.memberIds.length + 1} of ${c.capacity} places taken.',
        link: 'clubs:$clubId',
        about: about,
      );
    }
    if (by != studentId) {
      final who = directory.nameOf(by);
      inbox.notify(
        [studentId],
        kind: AlertKind.event,
        title: isMember ? 'You have left ${c.name}' : 'You are in ${c.name}',
        body: isMember ? '$who took you out.' : '$who signed you up.',
        link: 'clubs:$clubId',
        about: about,
      );
    }
    return true;
  }

  // Lost and found -----------------------------------------------------------

  /// Unclaimed first, then newest.
  List<LostItem> get lostItems => [..._lost]
    ..sort((a, b) {
      if (a.status != b.status) return a.status.index - b.status.index;
      return b.foundOn.compareTo(a.foundOn);
    });

  LostItem? _lostItem(String id) => _lost.where((l) => l.id == id).firstOrNull;

  static String _claim(String itemId) => '$itemId/claim';

  /// The front desk keeps the lost things, so it hears about finds and claims.
  void _tellDesk(
    String title,
    LostItem item, {
    required String by,
    required String about,
  }) => inbox.notify(
    {directory.firstWithRole(Role.frontDesk).id}..remove(by),
    kind: AlertKind.help,
    title: title,
    body: '${item.name}, found at ${item.place}.',
    link: 'lostFound',
    about: about,
  );

  void reportFound({
    required String name,
    required String place,
    required String by,
    String details = '',
  }) {
    final item = LostItem(
      id: newId('lost'),
      name: name,
      place: place,
      details: details,
      foundOn: now,
    );
    commit(() => _lost = [item, ..._lost]);
    _tellDesk(
      '${directory.nameOf(by)} found something',
      item,
      by: by,
      about: item.id,
    );
  }

  void claim(String itemId, String personId) {
    final item = _lostItem(itemId);
    if (item == null || item.status == LostStatus.claimed) return;
    commit(
      () => _lost = replaceWhere(
        _lost,
        (l) => l.id == itemId,
        (l) => l.claim(personId),
      ),
    );
    inbox.withdraw(_claim(itemId));
    _tellDesk(
      '${directory.nameOf(personId)} claimed something',
      item,
      by: personId,
      about: _claim(itemId),
    );
  }

  /// Hangs a claimed thing up again, when it was not theirs after all. Whoever
  /// claimed it hears or, when they gave it up themselves, the front desk if it
  /// knew.
  void putBack(String itemId, {required String by}) {
    final item = _lostItem(itemId);
    final claimedBy = item?.claimedBy;
    if (item == null || claimedBy == null) return;
    commit(
      () => _lost = replaceWhere(
        _lost,
        (l) => l.id == itemId,
        (l) => l.unclaim(),
      ),
    );
    final knew = inbox.withdraw(_claim(itemId));
    final own = claimedBy == by;
    inbox.notify(
      own ? knew : [claimedBy],
      kind: AlertKind.help,
      title: '${item.name} is back on the rail',
      body: own
          ? '${directory.nameOf(by)} says it is not theirs after all.'
          : 'The front desk put it back. Ask there if it is yours after all.',
      link: 'lostFound',
      about: _claim(itemId),
    );
  }

  /// Takes a thing off the rail once its owner has it.
  void handOver(String itemId) {
    commit(() => _lost = _lost.where((l) => l.id != itemId).toList());
    inbox
      ..withdraw(itemId)
      ..withdraw(_claim(itemId));
  }

  /// Hangs a thing back up as it was, after the wrong one was handed over.
  void undoHandOver(LostItem item) {
    if (_lostItem(item.id) != null) return;
    // Newest first, as it was.
    final older = _lost.indexWhere((l) => l.foundOn.isBefore(item.foundOn));
    commit(
      () => _lost = [..._lost]..insert(older < 0 ? _lost.length : older, item),
    );
  }

  @override
  String get key => 'community';

  @override
  Json toJson() => {
    'notices': [for (final n in _notices) n.toJson()],
    'events': [for (final e in _events) e.toJson()],
    'polls': [for (final p in _polls) p.toJson()],
    'clubs': [for (final c in _clubs) c.toJson()],
    'lost': [for (final l in _lost) l.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _notices = json.list('notices', Notice.fromJson);
    _events = json.list('events', SchoolEvent.fromJson);
    _polls = json.list('polls', Poll.fromJson);
    _clubs = json.list('clubs', Club.fromJson);
    _lost = json.list('lost', LostItem.fromJson);
  });
}
