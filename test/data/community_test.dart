import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  List<String> titles(String person) => [
    for (final a in s.inbox.forPerson(person)) a.title,
  ];

  group('an event', () {
    SchoolEvent plan(String by) => s.community.createEvent(
      title: 'Science club night',
      about: 'Bring a torch.',
      kind: EventKind.academic,
      startsAt: tuesday.add(const Duration(hours: 5)),
      endsAt: tuesday.add(const Duration(hours: 6)),
      place: 'Lab 2',
      createdBy: by,
      audience: const Audience(roles: {Role.student}, classIds: {'8B'}),
    );
    bool sees(String person) => s.community
        .eventsOn(person, tuesday)
        .any((e) => e.title == 'Science club night');

    test('stays in the calendar of whoever added it', () {
      for (final by in [Cast.okafor, Cast.cho, Cast.mbeki]) {
        s = demoSchool();
        plan(by);
        expect(sees(by), isTrue, reason: by);
        expect(sees(Cast.maya), isTrue);
        expect(sees(Cast.anita), isFalse);
      }
    });

    test('taken off again, tells whoever knew of it and nobody else', () {
      final e = plan(Cast.okafor);
      final [coming, read, unread] = s.directory
          .studentsIn('8B')
          .take(3)
          .map((p) => p.id)
          .toList();
      s.community.reply(e.id, coming, Rsvp.going);
      s.inbox.markRead(s.inbox.forPerson(read).first.id);
      s.community.removeEvent(e.id, by: Cast.okafor);
      expect(titles(coming).first, 'Science club night is cancelled');
      expect(titles(read).first, 'Science club night is cancelled');
      expect(titles(unread).join(), isNot(contains('Science club night')));
      expect(titles(Cast.okafor).join(), isNot(contains('Science club night')));
    });
  });

  test('a notice taken down leaves nothing in the notifications', () {
    final n = s.community.post(
      title: 'Wrong class',
      body: 'Ignore this.',
      authorId: Cast.okafor,
    );
    expect(titles(Cast.maya), contains('Wrong class'));
    s.community.removeNotice(n.id, by: Cast.cho);
    expect(titles(Cast.maya), isNot(contains('Wrong class')));
    expect(titles(Cast.okafor).first, 'Your notice was taken down');
  });

  group('lost and found', () {
    LostItem item(String id) =>
        s.community.lostItems.firstWhere((i) => i.id == id);

    test('the front desk hears of a find, unless it made it', () {
      s.community.reportFound(name: 'Green scarf', place: 'Gym', by: Cast.maya);
      expect(titles(Cast.mbeki).first, 'Maya Fernandes found something');
      final before = titles(Cast.mbeki).length;
      s.community.reportFound(name: 'Hat', place: 'Gate', by: Cast.mbeki);
      expect(titles(Cast.mbeki), hasLength(before));
    });

    test('a thing has one owner, however many claim it', () {
      s.community
        ..claim('lost-2', Cast.maya)
        ..claim('lost-2', Cast.leo);
      expect(item('lost-2').claimedBy, Cast.maya);
    });

    test('a wrong claim is put back, and whoever made it hears', () {
      s.community
        ..claim('lost-2', Cast.maya)
        ..putBack('lost-2', by: Cast.mbeki);
      expect(item('lost-2').status, LostStatus.found);
      expect(item('lost-2').claimedBy, isNull);
      expect(
        titles(Cast.maya).first,
        'Grey hoodie, medium is back on the rail',
      );
      expect(
        titles(Cast.mbeki),
        isNot(contains('Maya Fernandes claimed something')),
      );
    });

    test(
      'a claim taken back frees the thing, and the desk hears if it knew',
      () {
        final before = titles(Cast.mbeki);
        void slip() => s.community
          ..claim('lost-2', Cast.maya)
          ..putBack('lost-2', by: Cast.maya);
        slip();
        expect(item('lost-2').status, LostStatus.found);
        expect(titles(Cast.mbeki), before);

        s.community.claim('lost-2', Cast.maya);
        s.inbox.markAllRead(Cast.mbeki);
        s.community.putBack('lost-2', by: Cast.maya);
        expect(titles(Cast.mbeki), hasLength(before.length + 1));
        expect(titles(Cast.mbeki).first, contains('Grey hoodie, medium'));
        expect(titles(Cast.maya).join(), isNot(contains('Grey hoodie')));
        // Claimed for good, the desk reads only that.
        s.community.claim('lost-2', Cast.leo);
        expect(titles(Cast.mbeki), [
          'Leo Fernandes claimed something',
          ...before,
        ]);
      },
    );

    test('a find is still news once a claim on it is taken back', () {
      s.community.reportFound(name: 'Green scarf', place: 'Gym', by: Cast.leo);
      final scarf = s.community.lostItems
          .firstWhere((i) => i.name == 'Green scarf')
          .id;
      s.community
        ..claim(scarf, Cast.maya)
        ..putBack(scarf, by: Cast.maya);
      expect(titles(Cast.mbeki).first, 'Leo Fernandes found something');
    });

    test('a thing handed over leaves the rail, and can be hung back', () {
      s.community.claim('lost-2', Cast.maya);
      final was = item('lost-2');
      s.community.handOver('lost-2');
      expect(s.community.lostItems.map((i) => i.id), isNot(contains('lost-2')));
      s.community
        ..undoHandOver(was)
        ..undoHandOver(was);
      expect(item('lost-2').claimedBy, Cast.maya);
      expect(s.community.lostItems, hasLength(5));
    });
  });

  test('a child hears when a parent signs them up for a club or takes them '
      'out', () {
    final club = s.community.clubs.firstWhere(
      (c) => !c.isFull && !c.memberIds.contains(Cast.maya),
    );
    s.community.toggleClub(club.id, Cast.maya, by: Cast.anita);
    expect(titles(Cast.maya).first, 'You are in ${club.name}');
    s.community.toggleClub(club.id, Cast.maya, by: Cast.anita);
    expect(titles(Cast.maya).first, 'You have left ${club.name}');
    expect(
      titles(club.leadId),
      isNot(contains('Maya Fernandes joined ${club.name}')),
    );
  });
}
