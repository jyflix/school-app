import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'directory_store.dart';
import 'handover.dart';
import 'inbox_store.dart';
import 'store.dart';

/// The clubs: who runs them and who goes.
mixin ClubRecords on SchoolStore {
  DirectoryStore get directory;
  InboxStore get inbox;

  /// As they were joined. Whoever has left the school is still in here, so that
  /// they are back in their clubs if they come back.
  List<Club> _clubs = [];
  final _leaders = Handover();

  Json clubsToJson() => {
    'clubs': [for (final c in _clubs) c.toJson()],
    'leaders': _leaders.toJson(),
  };

  void restoreClubs(Json json) {
    _clubs = json.list('clubs', Club.fromJson);
    _leaders.restore(json.object('leaders'));
  }

  /// The clubs there are to begin with.
  @protected
  void openClubs(List<Club> clubs) => _clubs = [...clubs];

  bool _here(String id) => directory.find(id)?.active ?? false;

  /// Every club, with the members who are still at the school.
  List<Club> get clubs => [
    for (final c in _clubs)
      c.copyWith(memberIds: c.memberIds.where(_here).toSet()),
  ];
  Club club(String id) => clubs.firstWhere((c) => c.id == id);
  List<Club> clubsOf(String studentId) =>
      clubs.where((c) => c.memberIds.contains(studentId)).toList();

  /// Who runs a club, or null while the last one has left and nobody has taken
  /// over.
  Person? leaderOf(Club club) =>
      _here(club.leadId) ? directory.person(club.leadId) : null;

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

  void _change(String clubId, Club Function(Club) change) => commit(
    () => _clubs = replaceWhere(_clubs, (c) => c.id == clubId, change),
  );

  /// What was said about one member of a club, and about who runs it.
  static String _member(String clubId, String studentId) =>
      '$clubId/$studentId';
  static String _lead(String clubId) => '$clubId/lead';

  /// Joins or leaves. Returns false when the club is full. Its leader hears. A
  /// student hears about it when someone else, such as a parent, decided.
  bool toggleClub(String clubId, String studentId, {required String by}) {
    final c = club(clubId);
    final isMember = c.memberIds.contains(studentId);
    if (!isMember && c.isFull) return false;
    _change(
      clubId,
      (c) => c.copyWith(
        memberIds: isMember
            ? ({...c.memberIds}..remove(studentId))
            : {...c.memberIds, studentId},
      ),
    );
    final about = _member(clubId, studentId);
    // What its leader has not read yet and this cancel each other out.
    final leader = leaderOf(c);
    final unseen =
        leader != null &&
        inbox.forPerson(leader.id).any((a) => a.about == about && !a.read);
    inbox.withdraw(about);
    if (leader != null && !unseen) {
      final taken = c.memberIds.length + (isMember ? -1 : 1);
      inbox.notify(
        [leader.id],
        kind: AlertKind.event,
        title:
            '${directory.nameOf(studentId)} ${isMember ? 'left' : 'joined'} '
            '${c.name}',
        body: '$taken of ${c.capacity} places taken.',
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

  /// Gives a club to someone else to run. They hear, and so do its members and
  /// whoever ran it until now.
  void giveClub(String clubId, String personId, {required String by}) {
    final c = club(clubId);
    if (c.leadId == personId) return;
    _change(clubId, (c) => c.copyWith(leadId: personId));
    final about = _lead(clubId);
    final hear = _leaders
        .pass(inbox, about, from: c.leadId, to: personId, others: c.memberIds)
        .where((id) => id != by && _here(id))
        .toSet();
    void tell(Iterable<String> ids, String title, String body) => inbox.notify(
      ids,
      kind: AlertKind.event,
      title: title,
      body: body,
      link: 'clubs:$clubId',
      about: about,
    );
    final who = directory.nameOf(by);
    // Given back to someone who has left, when it was the wrong person.
    if (!_here(personId)) {
      return tell(
        hear,
        '${c.name} needs someone to run it',
        '$who is still looking.',
      );
    }
    tell(
      hear.where((id) => id == personId),
      'You run ${c.name} now',
      '$who chose you.',
    );
    tell(
      hear.where((id) => id != personId),
      '${directory.nameOf(personId)} runs ${c.name} now',
      'It meets when and where it did before.',
    );
  }

  /// Ends a club. Its members hear, and so do their parents, who may count on
  /// it for the afternoon.
  void closeClub(String clubId, {required String by}) {
    final c = club(clubId);
    commit(() => _clubs = _clubs.where((c) => c.id != clubId).toList());
    c.memberIds
        .map((id) => _member(clubId, id))
        .followedBy([_lead(clubId)])
        .forEach(inbox.withdraw);
    final who = directory.nameOf(by);
    final title = '${c.name} has closed';
    inbox.notify(
      {...c.memberIds, ?leaderOf(c)?.id}..remove(by),
      kind: AlertKind.event,
      title: title,
      body: '$who closed it.',
      link: 'clubs',
    );
    final children = <String, List<String>>{};
    for (final id in c.memberIds) {
      for (final g in directory.guardiansOf(id)) {
        (children[g.id] ??= []).add(directory.student(id).firstName);
      }
    }
    for (final MapEntry(key: parent, value: names) in children.entries) {
      inbox.notify(
        [parent],
        kind: AlertKind.event,
        title: title,
        body:
            '${names.join(' and ')} '
            '${names.length == 1 ? 'was a member' : 'were members'}. '
            '$who closed it.',
      );
    }
  }
}
