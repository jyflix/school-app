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
        .eventsFor(person)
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

  test('a notice taken down is news to those who had read it, once', () {
    final n = s.community.post(
      title: 'No school on Friday',
      body: 'The heating is off.',
      authorId: Cast.okafor,
    );
    final before = titles(Cast.maya).length;
    s.inbox.markAllRead(Cast.anita);
    // Someone who was not told, and read it on the board.
    s.inbox.withdraw(n.id, from: {Cast.leo});
    for (final id in [Cast.leo, Cast.anita, Cast.okafor, Cast.cho]) {
      s.community.readNotice(n.id, id);
    }
    s.community.removeNotice(n.id, by: Cast.cho);
    Iterable<String> gone(String id) =>
        titles(id).where((t) => t.contains('taken down'));
    expect(gone(Cast.anita), ['A notice was taken down']);
    expect(gone(Cast.leo), ['A notice was taken down']);
    expect(gone(Cast.okafor), ['Your notice was taken down']);
    expect(gone(Cast.cho), isEmpty);
    expect(titles(Cast.maya), hasLength(before - 1));
    expect(
      s.inbox.forPerson(Cast.anita).first.body,
      contains('No school on Friday'),
    );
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

  group('a club', () {
    Club robotics() => s.community.club('cl-robot');

    /// Signs students up until there is no place left.
    void fill() {
      for (final p in s.directory.students) {
        if (robotics().isFull) return;
        if (p.id == Cast.maya || robotics().memberIds.contains(p.id)) continue;
        s.community.toggleClub('cl-robot', p.id, by: p.id);
      }
    }

    test('gives the place of someone who left to someone else', () {
      fill();
      expect(
        s.community.toggleClub('cl-robot', Cast.maya, by: Cast.maya),
        isFalse,
      );
      final gone = robotics().memberIds.first;
      s.directory.setActive(gone, active: false);
      expect(robotics().memberIds, isNot(contains(gone)));
      expect(s.community.clubsOf(gone), isEmpty);
      expect(
        s.community.toggleClub('cl-robot', Cast.maya, by: Cast.maya),
        isTrue,
      );
      expect(titles(Cast.zhang).first, 'Maya Fernandes joined Robotics');
      // Brought back, they are a member again.
      s.directory.setActive(gone, active: true);
      expect(robotics().memberIds, containsAll([gone, Cast.maya]));
    });

    test('tells its leader when a member leaves', () {
      final old = robotics().memberIds.first;
      final name = s.directory.nameOf(old);
      s.community.toggleClub('cl-robot', old, by: old);
      expect(titles(Cast.zhang).first, '$name left Robotics');
      expect(
        s.inbox.forPerson(Cast.zhang).first.body,
        '13 of 16 places taken.',
      );

      s.community.toggleClub('cl-robot', Cast.maya, by: Cast.maya);
      s.inbox.markAllRead(Cast.zhang);
      s.community.toggleClub('cl-robot', Cast.maya, by: Cast.maya);
      expect(titles(Cast.zhang).first, 'Maya Fernandes left Robotics');
      expect(
        titles(Cast.zhang),
        isNot(contains('Maya Fernandes joined Robotics')),
      );
    });

    test('says nothing to its leader of what was undone unseen', () {
      final before = titles(Cast.zhang);
      s.community
        ..toggleClub('cl-robot', Cast.maya, by: Cast.maya)
        ..toggleClub('cl-robot', Cast.maya, by: Cast.maya);
      expect(titles(Cast.zhang), before);
    });

    test('that closes tells its members and their parents', () {
      s.community
        ..toggleClub('cl-robot', Cast.maya, by: Cast.maya)
        ..toggleClub('cl-robot', Cast.leo, by: Cast.anita);
      final members = robotics().memberIds;
      s.community.closeClub('cl-robot', by: Cast.zhang);
      expect(s.community.clubs.map((c) => c.id), isNot(contains('cl-robot')));
      for (final id in members) {
        expect(titles(id).first, 'Robotics has closed');
      }
      // Once, although two of her children were in it.
      final told = s.inbox
          .forPerson(Cast.anita)
          .where((a) => a.title == 'Robotics has closed')
          .toList();
      expect(told, hasLength(1));
      expect(told.single.body, contains('Maya'));
      expect(told.single.body, contains('Leo'));
      // What had been said of it no longer leads anywhere.
      expect(titles(Cast.leo), isNot(contains('You are in Robotics')));
      expect(titles(Cast.zhang).join(), isNot(contains('Robotics')));
    });

    test('closed by the principal, tells whoever ran it too', () {
      s.community.closeClub('cl-robot', by: Cast.cho);
      expect(titles(Cast.zhang).first, 'Robotics has closed');
      expect(titles(Cast.cho), isNot(contains('Robotics has closed')));
    });

    test('has nobody to run it once its leader has left', () {
      Club garden() => s.community.club('cl-garden');
      expect(s.community.leaderOf(garden())?.id, Cast.okafor);
      s.directory.setActive(Cast.okafor, active: false);
      expect(s.community.leaderOf(garden()), isNull);

      s.community.giveClub('cl-garden', Cast.bell, by: Cast.cho);
      expect(s.community.leaderOf(garden())?.id, Cast.bell);
      expect(titles(Cast.bell).first, 'You run Eco garden now');
      expect(titles(Cast.maya).first, 'Mr Bell runs Eco garden now');

      // The wrong person, and taken back at once.
      s.community.giveClub('cl-garden', Cast.okafor, by: Cast.cho);
      expect(s.community.leaderOf(garden()), isNull);
      expect(titles(Cast.bell).join(), isNot(contains('Eco garden')));
      expect(titles(Cast.maya).join(), isNot(contains('Eco garden')));

      s.directory.setActive(Cast.okafor, active: true);
      expect(s.community.leaderOf(garden())?.id, Cast.okafor);
    });

    test('changes hands, and whoever ran it hears too', () {
      s.community.giveClub('cl-robot', Cast.bell, by: Cast.cho);
      expect(titles(Cast.zhang).first, 'Mr Bell runs Robotics now');
      expect(titles(Cast.bell).first, 'You run Robotics now');
      final member = robotics().memberIds.first;
      s.inbox.markAllRead(member);

      // Mr Bell had not seen it yet, so he never knew that he ran it.
      s.community.giveClub('cl-robot', Cast.petrov, by: Cast.cho);
      expect(titles(Cast.bell).join(), isNot(contains('Robotics')));
      expect(titles(Cast.petrov).first, 'You run Robotics now');
      expect(titles(member).first, 'Mr Petrov runs Robotics now');
    });

    test('given back, is news only to those who had read of the change', () {
      final [read, unread] = robotics().memberIds.take(2).toList();
      final before = {
        for (final id in [Cast.zhang, Cast.bell, unread]) id: titles(id),
      };
      s.community.giveClub('cl-robot', Cast.bell, by: Cast.cho);
      s.inbox.markAllRead(read);
      s.community.giveClub('cl-robot', Cast.zhang, by: Cast.cho);
      expect(titles(read).first, 'Mr Zhang runs Robotics now');
      for (final MapEntry(key: id, value: known) in before.entries) {
        expect(titles(id), known);
      }
    });

    group('that changes hands more than once', () {
      late void Function(Duration) pass;
      late String ada, ben;
      setUp(() {
        (s, pass) = tickingSchool();
        [ada, ben] = robotics().memberIds.take(2).toList();
      });

      void give(String to) =>
          s.community.giveClub('cl-robot', to, by: Cast.cho);

      /// What somebody's list says about who runs it.
      List<String> says(String id) => [
        for (final a in s.inbox.toldAbout(id, 'cl-robot/lead')) a.title,
      ];

      test('is news to whoever ran it in the morning', () {
        give(Cast.bell);
        give(Cast.petrov);
        expect(says(Cast.zhang), ['Mr Petrov runs Robotics now']);
        expect(says(Cast.bell), isEmpty);
        // Whether or not he had read of the first change.
        s.inbox.markAllRead(Cast.zhang);
        give(Cast.moreno);
        expect(says(Cast.zhang), ['Ms Moreno runs Robotics now']);
      });

      test('and goes back one step, tells everyone who has it', () {
        give(Cast.bell);
        give(Cast.petrov);
        give(Cast.bell);
        expect(says(Cast.bell), ['You run Robotics now']);
        expect(says(Cast.petrov), isEmpty);
        for (final id in [Cast.zhang, ada]) {
          expect(says(id), ['Mr Bell runs Robotics now']);
        }
      });

      test('and goes all the way back, is news to those who had read of any '
          'change', () {
        give(Cast.bell);
        s.inbox.markAllRead(ada);
        give(Cast.petrov);
        give(Cast.zhang);
        expect(says(ada), ['Mr Zhang runs Robotics now']);
        for (final id in [ben, Cast.zhang, Cast.bell, Cast.petrov]) {
          expect(says(id), isEmpty, reason: id);
        }
      });

      test('a day later and back, tells whoever missed the first change', () {
        give(Cast.bell);
        s.inbox.markAllRead(ada);
        pass(const Duration(days: 1));
        // The app was closed for the night.
        s = reopened(s);
        give(Cast.petrov);
        give(Cast.bell);
        expect(says(ada), isEmpty, reason: 'she knows it is Mr Bell');
        expect(says(ben), ['Mr Bell runs Robotics now']);
        expect(says(Cast.zhang), ['Mr Bell runs Robotics now']);
        expect(says(Cast.bell), ['You run Robotics now']);
      });

      test(
        'says nothing more to whoever ran it another day, or has left it',
        () {
          give(Cast.bell);
          s.inbox.markAllRead(Cast.zhang);
          s.community.toggleClub('cl-robot', ada, by: ada);
          pass(const Duration(days: 1));
          final unread = s.inbox.unread(Cast.zhang);
          give(Cast.petrov);
          expect(s.inbox.unread(Cast.zhang), unread);
          expect(says(ada), isEmpty);
        },
      );
    });
  });

  group('a poll', () {
    Poll ask() => s.community.createPoll(
      question: 'Pizza or pasta?',
      options: const ['Pizza', 'Pasta'],
      authorId: Cast.okafor,
      closesAt: tuesday.add(const Duration(hours: 5)),
      audience: const Audience(roles: {Role.student}, classIds: {'8B'}),
    );
    bool sees(String person, Poll p) =>
        s.community.pollsFor(person).any((x) => x.id == p.id);

    test('taken back, tells whoever voted or had read of it', () {
      final poll = ask();
      final [voted, read, unread] = s.directory
          .studentsIn('8B')
          .take(3)
          .map((p) => p.id)
          .toList();
      s.community.vote(poll.id, voted, 0);
      s.inbox.markRead(s.inbox.forPerson(read).first.id);
      final before = titles(unread).length;
      s.community.takeBackPoll(poll.id, by: Cast.okafor);
      expect(sees(voted, poll), isFalse);
      expect(titles(voted).first, 'A poll was taken back');
      expect(titles(read).first, 'A poll was taken back');
      expect(titles(unread), hasLength(before - 1));
      expect(titles(Cast.okafor).join(), isNot(contains('poll')));
    });

    test('taken back by the principal, is not said to be hers', () {
      final poll = ask();
      s.community
        ..vote(poll.id, Cast.maya, 0)
        ..takeBackPoll(poll.id, by: Cast.cho);
      Iterable<AppAlert> news(String id) => s.inbox
          .forPerson(id)
          .where((a) => a.body.contains('Pizza or pasta?'));
      final [mine] = news(Cast.okafor).toList();
      final [voted] = news(Cast.maya).toList();
      expect(mine.title, 'Your poll was taken back');
      expect(voted.title, 'A poll was taken back');
      for (final a in [mine, voted]) {
        expect(a.body, startsWith('Dr Cho took it back'));
      }
    });

    test('takes no vote once it has closed', () {
      final (school, pass) = tickingSchool();
      s = school;
      final poll = ask();
      expect(s.community.vote(poll.id, Cast.maya, 0), isTrue);
      pass(const Duration(hours: 6));
      expect(s.community.vote(poll.id, Cast.maya, 1), isFalse);
      final now = s.community
          .pollsFor(Cast.maya)
          .firstWhere((p) => p.id == poll.id);
      expect(now.votes[Cast.maya], 0);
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
