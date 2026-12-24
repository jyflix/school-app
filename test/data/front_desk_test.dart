import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  /// What one person is told while [act] runs, newest first.
  List<AppAlert> told(String person, void Function() act) {
    final before = {for (final a in s.inbox.forPerson(person)) a.id};
    act();
    return [
      for (final a in s.inbox.forPerson(person))
        if (!before.contains(a.id)) a,
    ];
  }

  group('requests to the office', () {
    Ticket ask() => s.frontDesk.raise(
      title: 'Cars at the crossing',
      details: 'They do not slow down.',
      area: TicketArea.safety,
      raisedBy: Cast.anita,
    );

    test('one that is sent back reaches the whole office', () {
      final t = ask();
      s.frontDesk.setStatus(t.id, TicketStatus.solved, Cast.mbeki);
      void reopen() =>
          s.frontDesk.setStatus(t.id, TicketStatus.open, Cast.anita);
      final desk = told(Cast.mbeki, reopen).single;
      expect(desk.title, 'Still not right: Cars at the crossing');
      expect(desk.link, 'helpdesk:${t.id}');
      s.frontDesk.setStatus(t.id, TicketStatus.solved, Cast.mbeki);
      expect(told(Cast.cho, reopen), hasLength(1));
      expect(told(Cast.anita, reopen), isEmpty);
    });

    test('a follow-up nobody has answered yet reaches the whole office', () {
      final t = ask();
      void add() => s.frontDesk.replyTo(t.id, Cast.anita, 'One nearly hit us.');
      expect(told(Cast.mbeki, add).single.body, 'One nearly hit us.');
      expect(told(Cast.cho, add), hasLength(1));

      // Once someone has taken it up, it is between the two of them.
      expect(
        told(Cast.anita, () => s.frontDesk.replyTo(t.id, Cast.mbeki, 'On it.')),
        hasLength(1),
      );
      expect(told(Cast.cho, add), isEmpty);
      expect(told(Cast.mbeki, add), hasLength(1));
    });

    test('the front desk is not told what it did itself', () {
      final t = s.frontDesk.raise(
        title: 'The printer is stuck',
        details: '',
        area: TicketArea.technology,
        raisedBy: Cast.mbeki,
      );
      expect(
        told(Cast.mbeki, () {
          s.frontDesk
            ..replyTo(t.id, Cast.mbeki, 'It hums, too.')
            ..setStatus(t.id, TicketStatus.solved, Cast.mbeki)
            ..setStatus(t.id, TicketStatus.open, Cast.mbeki);
        }),
        isEmpty,
      );
    });
  });

  group('the sick bay', () {
    HealthVisit visit() => s.frontDesk.healthVisits(studentId: Cast.leo).first;
    void log() => s.frontDesk.logHealthVisit(
      studentId: Cast.leo,
      complaint: 'Bumped his head',
      care: 'Ice pack.',
      outcome: CareOutcome.resting,
    );

    test('parents hear when a resting child is sent home', () {
      log();
      void home() =>
          s.frontDesk.updateOutcome(visit().id, CareOutcome.sentHome);
      final news = told(Cast.anita, home).single;
      expect(news.title, 'Leo is going home');
      expect(news.link, 'health:${Cast.leo}');
      expect(told(Cast.anita, home), isEmpty, reason: 'nothing changed');
    });

    test('a slip of the finger leaves only the right news', () {
      log();
      final news = told(Cast.anita, () {
        s.frontDesk
          ..updateOutcome(visit().id, CareOutcome.sentHome)
          ..updateOutcome(visit().id, CareOutcome.backToClass);
      });
      expect(news.map((a) => a.title), ['Leo is back in class']);
    });

    test('putting an old visit right does not say it is happening now', () {
      final old = visit();
      expect(sameDay(old.at, tuesday), isFalse);
      expect(
        told(
          Cast.anita,
          () => s.frontDesk.updateOutcome(old.id, CareOutcome.sentHome),
        ),
        isEmpty,
      );
      expect(visit().outcome, CareOutcome.sentHome);
    });
  });

  group('a gate pass', () {
    GatePass make([Duration wait = const Duration(hours: 2)]) =>
        s.frontDesk.createPass(
          studentId: Cast.maya,
          createdBy: Cast.anita,
          pickupBy: 'Rosa Fernandes',
          relation: 'Grandmother',
          pickupAt: s.clock.now.add(wait),
          reason: 'Dentist.',
        );

    test('tells the student, and says when', () {
      late GatePass pass;
      final news = told(Cast.maya, () => pass = make()).single;
      expect(news.title, 'You are leaving early today');
      expect(news.body, contains('Rosa Fernandes'));
      expect(news.body, contains('at 12:24'));
      expect(news.link, 'gatePass:${pass.id}');

      final later = told(Cast.mbeki, () => make(const Duration(days: 2)));
      expect(later.single.body, contains('on Thursday at 10:24'));
    });

    test('called off, is taken back, and told only to who had read of it', () {
      final pass = make();
      s.inbox.markRead(s.inbox.forPerson(Cast.maya).first.id);
      final before = s.inbox.forPerson(Cast.mbeki).length;
      s.frontDesk.cancelPass(pass.id);
      expect(
        s.inbox.forPerson(Cast.maya).first.title,
        'You are not leaving early today',
      );
      expect(s.inbox.forPerson(Cast.mbeki), hasLength(before - 1));
      // Pressing it again changes nothing.
      expect(told(Cast.maya, () => s.frontDesk.cancelPass(pass.id)), isEmpty);
    });
  });
}
