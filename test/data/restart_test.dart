import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

/// The app is closed and opened all the time. What was saved comes back as it
/// was, and nobody hears old news twice, although the stores follow each other.
void main() {
  Map<String, String> saved(School s) => {
    for (final store in s.stores) store.key: jsonEncode(store.toJson()),
  };

  /// The same school, after the app was closed and opened.
  School reopen(School s) {
    final kept = saved(s);
    final again = demoSchool(s.clock.now);
    for (final store in again.stores) {
      store.restore((jsonDecode(kept[store.key]!) as Map).cast());
    }
    return again;
  }

  /// Has every store look again at who is here and who teaches what.
  void stir(School s) {
    s.directory.updatePerson(s.directory.person(Cast.maya));
    for (final follow in s.timetable.followers) {
      follow();
    }
  }

  final tomorrow = DateTime(2026, 3, 18);
  LeaveRequest away(School s, String id, DateTime from, DateTime to) {
    s.leave.apply(
      personId: id,
      requestedBy: id == Cast.maya ? Cast.anita : id,
      kind: LeaveKind.sick,
      from: from,
      to: to,
      reason: 'Fever',
    );
    return s.leave.madeBy(id == Cast.maya ? Cast.anita : id).first;
  }

  final days = <String, void Function(School s)>{
    'nothing happened': (s) {},
    'a teacher with meetings is away': (s) {
      final slots = s.family.slots(teacherId: Cast.okafor);
      final slot = slots.firstWhere((x) => !x.isBooked);
      s.family.book(slot.id, guardianId: Cast.anita, studentId: Cast.maya);
      final day = dayOf(slot.startsAt);
      s.leave.decide(away(s, Cast.okafor, day, day).id, approve: true);
      expect(
        s.inbox.forPerson(Cast.anita).any((a) => a.title.endsWith('is off')),
        isTrue,
      );
    },
    'a teacher with questions and marking leaves': (s) {
      s.learning.ask(
        studentId: Cast.maya,
        teacherId: Cast.okafor,
        subjectId: 'science',
        question: 'Why is the sky blue?',
      );
      s.directory.setActive(Cast.okafor, active: false);
    },
    'a student with lunches leaves': (s) {
      s.canteen.topUp(Cast.maya, 5000, by: Cast.anita);
      final dish = s.canteen.menuOn(tomorrow).first;
      s.canteen.order(Cast.maya, tomorrow, [dish.id]);
      s.directory.setActive(Cast.maya, active: false);
      expect(s.canteen.orderFor(Cast.maya, tomorrow), isNull);
    },
    'a student with lunches is given days off': (s) {
      s.canteen.topUp(Cast.maya, 5000, by: Cast.anita);
      final dish = s.canteen.menuOn(tomorrow).first;
      s.canteen.order(Cast.maya, tomorrow, [dish.id]);
      final request = away(s, Cast.maya, tomorrow, tomorrow);
      s.leave.decide(request.id, approve: true);
    },
    'a class gets another teacher': (s) {
      away(s, Cast.maya, tomorrow, tomorrow);
      s.directory.setHomeroom('8B', Cast.moreno);
    },
    'a club, a poll and homework are taken back': (s) {
      final club = s.community.clubsOf(Cast.maya).firstOrNull;
      if (club != null) s.community.closeClub(club.id, by: Cast.cho);
      final poll = s.community.createPoll(
        question: 'Which day?',
        options: ['Monday', 'Friday'],
        authorId: Cast.cho,
        closesAt: tomorrow,
      );
      s.community
        ..vote(poll.id, Cast.maya, 1)
        ..takeBackPoll(poll.id, by: Cast.cho);
      final homework = s.homework.assign(
        classId: '8B',
        subjectId: 'science',
        teacherId: Cast.okafor,
        title: 'Clouds',
        brief: 'Draw three.',
        dueOn: tomorrow,
      );
      s.homework.takeBack(homework.id);
    },
  };

  for (final MapEntry(key: day, value: happens) in days.entries) {
    test('after a day when $day', () {
      final s = demoSchool();
      happens(s);
      final before = saved(s);
      final again = reopen(s);
      expect(saved(again), before);
      stir(again);
      expect(saved(again), before);
    });
  }
}
