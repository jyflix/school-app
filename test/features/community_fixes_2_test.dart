import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/app/shell.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

Future<void> _open(
  WidgetTester tester,
  School s,
  Feature feature, {
  required String as,
  String? arg,
  Size size = Screens.phone,
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  s.session.signInAs(as);
  useScreen(tester, size);
  await tester.pumpWidget(const SizedBox());
  await pumpPage(
    tester,
    s,
    appPages.build(feature, arg),
    textScale: textScale,
    brightness: brightness,
  );
  await settle(tester);
}

/// The page as people see it: light, dark, and small with large text.
Future<void> _look(
  WidgetTester tester,
  School s,
  String name,
  Feature feature, {
  required String as,
  String? arg,
}) async {
  for (final (tag, size, scale, brightness) in [
    ('light', Screens.phone, 1.0, Brightness.light),
    ('dark', Screens.phone, 1.0, Brightness.dark),
    ('small', Screens.small, 1.6, Brightness.light),
  ]) {
    await _open(
      tester,
      s,
      feature,
      as: as,
      arg: arg,
      size: size,
      textScale: scale,
      brightness: brightness,
    );
    expect(tester.takeException(), isNull, reason: '$name $tag');
    await shot(tester, '$name-$tag');
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await settle(tester, 300);
  await tester.tap(finder.first);
  await settle(tester, 900);
}

void main() {
  setUpAll(loadAppFonts);
  late School s;
  setUp(() => s = demoSchool());

  group('once a teacher has left', () {
    setUp(() => s.directory.setActive(Cast.okafor, active: false));

    testWidgets('no page sends a family to them', (tester) async {
      s.session
        ..signInAs(Cast.anita)
        ..pickChild(Cast.maya);
      for (final f in [Feature.meetings, Feature.child, Feature.directory]) {
        await _open(tester, s, f, as: Cast.anita, size: const Size(390, 2600));
        // Merits he gave stay his.
        expect(find.text('Ms Solberg'), findsWidgets, reason: f.name);
        expect(find.text('Mr Okafor'), findsNothing, reason: f.name);
      }
      await _open(tester, s, Feature.questions, as: Cast.maya);
      await _tap(tester, find.text('Ask a question'));
      expect(find.text('Science'), findsNothing);
    });

    testWidgets('whoever stands in is not called the class teacher', (
      tester,
    ) async {
      for (final f in [Feature.child, Feature.directory]) {
        await _look(tester, s, 'stand-in-${f.name}', f, as: Cast.anita);
        expect(find.textContaining('Looks after 8B for now'), findsOneWidget);
        expect(find.textContaining('Class teacher'), findsNothing);
      }
    });

    testWidgets('the principal gives their club to someone else', (
      tester,
    ) async {
      await _look(
        tester,
        s,
        'club-left',
        Feature.clubs,
        as: Cast.anita,
        arg: 'cl-garden',
      );
      expect(find.text('Needs someone to run it'), findsOneWidget);
      expect(find.text('Run by'), findsNothing);
      expect(find.text('Choose someone'), findsNothing);

      await _look(tester, s, 'today-left', Feature.today, as: Cast.cho);
      await _tap(tester, find.textContaining('club needs someone to run it'));
      await shot(tester, 'club-left-cho');
      await _tap(tester, find.text('Choose someone'));
      await shot(tester, 'club-choose');
      await tester.enterText(find.byType(TextField), 'okafor');
      await settle(tester, 300);
      expect(find.text('Mr Okafor'), findsNothing);
      await tester.enterText(find.byType(TextField), 'petrov');
      await settle(tester, 300);
      await _tap(tester, find.text('Mr Petrov'));
      String? leader() =>
          s.community.leaderOf(s.community.club('cl-garden'))?.id;
      expect(leader(), Cast.petrov);
      expect(find.text('Run by'), findsOneWidget);
      await shot(tester, 'club-chosen');
      await _tap(tester, find.text('Undo'));
      expect(leader(), isNull);
      expect(find.text('Needs someone to run it'), findsOneWidget);

      // The wrong person can be put right later too.
      s.community.giveClub('cl-garden', Cast.petrov, by: Cast.cho);
      await settle(tester);
      await _tap(tester, find.text('Choose someone else'));
      await tester.enterText(find.byType(TextField), 'petrov');
      await settle(tester, 300);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Mr Petrov'),
        ),
        findsNothing,
      );
      await tester.enterText(find.byType(TextField), 'zhang');
      await settle(tester, 300);
      await _tap(tester, find.text('Mr Zhang'));
      expect(leader(), Cast.zhang);
    });

    testWidgets('they are not counted among those coming', (tester) async {
      s.community.reply('ev-fair', Cast.okafor, Rsvp.going);
      String going() =>
          tester.widget<Text>(find.textContaining(RegExp(r'^\d+ going'))).data!;
      await _open(tester, s, Feature.calendar, as: Cast.maya, arg: 'ev-fair');
      final without = going();
      s.directory.setActive(Cast.okafor, active: true);
      await _open(tester, s, Feature.calendar, as: Cast.maya, arg: 'ev-fair');
      expect(
        int.parse(going().split(' ').first),
        int.parse(without.split(' ').first) + 1,
      );
    });

    testWidgets('nobody is asked for marks they can no longer give', (
      tester,
    ) async {
      await _look(tester, s, 'exams-left', Feature.exams, as: Cast.cho);
      expect(find.text('Mr Okafor has left'), findsOneWidget);
      final row = find.ancestor(
        of: find.text('Mr Okafor has left'),
        matching: find.byType(RowTile),
      );
      expect(
        find.descendant(of: row, matching: find.text('Message')),
        findsNothing,
      );
      await _tap(tester, row);
      expect(find.text('Mr Okafor'), findsWidgets);
      await shot(tester, 'exams-left-lessons');
    });

    testWidgets('their page says so, and their chat takes no more messages', (
      tester,
    ) async {
      await _look(
        tester,
        s,
        'person-left',
        Feature.directory,
        as: Cast.maya,
        arg: Cast.okafor,
      );
      expect(find.text('Mr Okafor has left the school.'), findsOneWidget);
      for (final gone in ['Message', 'Call', 'Email', 'At school']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      await _look(
        tester,
        s,
        'chat-left',
        Feature.chat,
        as: Cast.maya,
        arg: 'ch-maya-okafor',
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('has left the school'), findsOneWidget);
      final before = s.chat.thread('ch-maya-okafor')!.messages.length;
      s.chat.send('ch-maya-okafor', Cast.maya, 'Are you there?');
      expect(s.chat.thread('ch-maya-okafor')!.messages, hasLength(before));
      // Others are still in the group.
      await _open(tester, s, Feature.chat, as: Cast.maya, arg: 'ch-8b-science');
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('an open question says who will answer it', (tester) async {
      s.directory.setActive(Cast.okafor, active: true);
      s.learning.ask(
        studentId: Cast.maya,
        teacherId: Cast.okafor,
        subjectId: 'science',
        question: 'Why is the sky blue?',
      );
      final id = s.learning.doubts(studentId: Cast.maya).first.id;
      s.directory.setActive(Cast.okafor, active: false);
      await _look(
        tester,
        s,
        'left-question',
        Feature.questions,
        as: Cast.maya,
        arg: id,
      );
      expect(find.textContaining('has left the school'), findsOneWidget);
      expect(find.textContaining('when Mr Okafor replies'), findsNothing);
    });
  });

  group('once a driver has left', () {
    setUp(() => s.directory.setActive(Cast.nowak, active: false));

    testWidgets('everyone sees that the bus has nobody yet', (tester) async {
      for (final (name, who, feature, arg) in [
        ('family', Cast.anita, Feature.bus, null),
        ('office', Cast.mbeki, Feature.transport, 'north'),
        ('routes', Cast.mbeki, Feature.transport, null),
      ]) {
        await _open(
          tester,
          s,
          feature,
          as: who,
          arg: arg,
          size: const Size(390, 2400),
        );
        await shot(tester, 'no-driver-$name');
        expect(find.text('No driver yet'), findsOneWidget, reason: name);
        expect(roundButton('Call Mr Nowak'), findsNothing, reason: name);
        expect(find.textContaining('driver is told'), findsNothing);
        expect(find.textContaining('Mr Nowak,'), findsNothing, reason: name);
        // Only the principal decides who drives.
        expect(find.text('Open People'), findsNothing, reason: name);
      }
    });

    testWidgets('the principal gives the bus to another driver', (
      tester,
    ) async {
      String? driver() =>
          s.transport.driverOf(s.transport.route('north'))?.displayName;
      useScreen(tester, Screens.phone);
      await pumpPage(tester, s, const RoleShell(), role: Role.admin);
      await settle(tester);
      await _tap(tester, find.textContaining('bus has no driver'));
      // Everyone else has a route already.
      expect(find.text('Choose a driver'), findsNothing);
      await _tap(tester, find.text('Open People'));
      expect(find.text('Add someone'), findsOneWidget);

      s.directory.hire(
        name: 'Rosa Lind',
        role: Role.driver,
        title: 'Bus driver',
        phone: '+1 642 555 0101',
        monthlyPay: 300000,
      );
      await _look(
        tester,
        s,
        'route-choose',
        Feature.transport,
        as: Cast.cho,
        arg: 'north',
      );
      await _tap(tester, find.text('Choose a driver'));
      await _tap(tester, find.text('Rosa Lind'));
      expect(driver(), 'Rosa Lind');
      expect(find.text('No driver yet'), findsNothing);
      await shot(tester, 'route-chosen');
      await _tap(tester, find.text('Undo'));
      expect(driver(), isNull);
      expect(find.text('No driver yet'), findsOneWidget);

      // The wrong person can be put right later too.
      s.transport.giveRoute(
        'north',
        s.transport.freeDrivers.single.id,
        by: Cast.cho,
      );
      s.directory.setActive(Cast.nowak, active: true);
      await settle(tester);
      await _tap(tester, find.text('Choose someone else'));
      await _tap(tester, find.text('Mr Nowak'));
      expect(driver(), 'Mr Nowak');
    });
  });

  testWidgets('marking someone as left says what they leave behind', (
    tester,
  ) async {
    for (final (name, who, what) in [
      ('teacher', Cast.okafor, 'Eco garden will need someone to run it.'),
      ('driver', Cast.nowak, 'The North loop will need a new driver.'),
    ]) {
      await _open(
        tester,
        s,
        Feature.people,
        as: Cast.cho,
        arg: who,
        size: const Size(390, 1500),
      );
      await _tap(tester, find.text('Mark as left'));
      await shot(tester, 'leaving-$name');
      expect(find.textContaining(what), findsOneWidget, reason: name);
    }
  });

  testWidgets('the principal hears that a day off calls meetings off', (
    tester,
  ) async {
    final slot = s.family.slots(teacherId: Cast.okafor).first;
    s.family.book(slot.id, guardianId: Cast.anita, studentId: Cast.maya);
    s.leave.apply(
      personId: Cast.okafor,
      requestedBy: Cast.okafor,
      kind: LeaveKind.family,
      from: slot.startsAt,
      to: slot.startsAt,
      reason: 'My sister is getting married.',
    );
    final id = s.leave.madeBy(Cast.okafor).first.id;
    await _look(
      tester,
      s,
      'leave-meetings',
      Feature.approvals,
      as: Cast.cho,
      arg: id,
    );
    final booked = s.family
        .slots(teacherId: Cast.okafor)
        .where((x) => x.isBooked)
        .length;
    expect(
      find.textContaining('$booked families have booked a meeting then'),
      findsOneWidget,
    );
  });

  testWidgets('news of a meeting that is off shows the child it was about', (
    tester,
  ) async {
    s.session
      ..signInAs(Cast.anita)
      ..pickChild(Cast.maya);
    s.directory.setActive(Cast.diallo, active: false);
    final news = s.inbox.forPerson(Cast.anita).first;
    expect(news.link, 'meetings:${Cast.leo}');
    await _look(
      tester,
      s,
      'left-meetings',
      Feature.meetings,
      as: Cast.anita,
      arg: Cast.leo,
    );
    expect(s.session.focusStudent.id, Cast.leo);
    expect(find.textContaining('Diallo'), findsNothing);
  });

  testWidgets('a thing claimed by mistake can be given back', (tester) async {
    LostStatus bottle() =>
        s.community.lostItems.firstWhere((i) => i.id == 'lost-1').status;
    await _open(tester, s, Feature.lostFound, as: Cast.maya);
    await _tap(tester, find.text('Blue water bottle'));
    await _tap(tester, find.text('This is mine'));
    expect(bottle(), LostStatus.claimed);
    await _tap(tester, find.text('Undo'));
    expect(bottle(), LostStatus.found);

    s.community.claim('lost-1', Cast.maya);
    for (final (tag, size, scale, brightness) in [
      ('light', Screens.phone, 1.0, Brightness.light),
      ('dark', Screens.phone, 1.0, Brightness.dark),
      ('small', Screens.small, 1.6, Brightness.light),
    ]) {
      await _open(
        tester,
        s,
        Feature.lostFound,
        as: Cast.maya,
        size: size,
        textScale: scale,
        brightness: brightness,
      );
      await _tap(tester, find.text('Blue water bottle'));
      await shot(tester, 'claimed-$tag');
      await _tap(tester, find.text('It is not mine after all'));
      await shot(tester, 'claimed-ask-$tag');
      expect(tester.takeException(), isNull);
    }
    await _tap(tester, find.text('Put it back'));
    expect(bottle(), LostStatus.found);

    // Nobody can do that for someone else.
    s.community.claim('lost-1', Cast.maya);
    await _open(tester, s, Feature.lostFound, as: Cast.anita);
    await _tap(tester, find.text('Blue water bottle'));
    expect(find.text('It is not mine after all'), findsNothing);
  });

  testWidgets('whoever runs a club can close it', (tester) async {
    await _open(tester, s, Feature.clubs, as: Cast.petrov, arg: 'cl-robot');
    expect(find.text('Close the club'), findsNothing);
    await _look(
      tester,
      s,
      'club-lead',
      Feature.clubs,
      as: Cast.zhang,
      arg: 'cl-robot',
    );
    await _open(tester, s, Feature.clubs, as: Cast.zhang);
    await _tap(tester, find.text('Robotics'));
    await _tap(tester, find.text('Close the club'));
    await shot(tester, 'club-close');
    expect(find.textContaining('14 members'), findsWidgets);
    await _tap(tester, find.text('Close the club').last);
    expect(find.text('Robotics'), findsNothing);
    expect(find.text('Robotics has closed'), findsOneWidget);
    expect(find.text('Start a club'), findsOneWidget);
  });

  testWidgets('a poll closes on the page, and a late vote is not dropped', (
    tester,
  ) async {
    final (school, wait) = tickingSchool();
    final ask = school.community.createPoll(
      question: 'Trip to the coast or the hills?',
      options: const ['Coast', 'Hills'],
      authorId: Cast.okafor,
      closesAt: tuesday.add(const Duration(minutes: 1)),
    );
    await _open(tester, school, Feature.polls, as: Cast.maya);
    expect(find.text('Closes today. For everyone.'), findsOneWidget);

    // Its time comes, and the page has not noticed yet.
    wait(const Duration(minutes: 1));
    await tester.tap(find.text('Hills'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('This poll has just closed.'), findsOneWidget);
    expect(
      school.community.pollsFor(Cast.maya).firstWhere((p) => p.id == ask.id),
      isA<Poll>().having((p) => p.votes, 'votes', isEmpty),
    );

    // Nobody has to touch the page for it to show.
    school.clock.wake();
    await settle(tester);
    expect(find.text('Closed today.'), findsOneWidget);
  });

  testWidgets('whoever asked can take a poll back', (tester) async {
    await _open(tester, s, Feature.polls, as: Cast.okafor);
    final ask = s.community.createPoll(
      question: 'Trip to the coast or the hills?',
      options: const ['Coast', 'Hills'],
      authorId: Cast.okafor,
      closesAt: DateTime(2026, 3, 20, 15),
    );
    s.community.vote(ask.id, Cast.maya, 1);
    for (final (who, offered) in [
      (Cast.maya, false),
      (Cast.zhang, false),
      (Cast.okafor, true),
      (Cast.cho, true),
    ]) {
      await _open(tester, s, Feature.polls, as: who);
      final card = find.ancestor(
        of: find.text(ask.question),
        matching: find.byWidgetPredicate(
          (w) => '${w.runtimeType}' == 'PollView',
        ),
      );
      expect(
        find.descendant(of: card, matching: find.text('Take the poll back')),
        offered ? findsOneWidget : findsNothing,
        reason: who,
      );
    }
    await _look(tester, s, 'poll-mine', Feature.polls, as: Cast.okafor);
    await _tap(tester, find.text('Take the poll back'));
    await shot(tester, 'poll-back');
    expect(find.textContaining('1 vote'), findsWidgets);
    await _tap(tester, find.text('Take the poll back').last);
    expect(find.text(ask.question), findsNothing);
    expect(find.text('Poll taken back'), findsOneWidget);
    expect(s.inbox.forPerson(Cast.maya).first.title, 'A poll was taken back');
  });

  group('writing begun in a sheet is not lost', () {
    // The page, what opens the sheet, and its title.
    final sheets = <String, (Feature, String, String?, String, String)>{
      'a request': (
        Feature.helpdesk,
        Cast.okafor,
        null,
        'Ask for help',
        'What is wrong?',
      ),
      'a found thing': (
        Feature.lostFound,
        Cast.maya,
        null,
        'I found something',
        'What did you find?',
      ),
      'news for the health card': (
        Feature.health,
        Cast.anita,
        Cast.maya,
        'Tell the front desk',
        'What has changed?',
      ),
      'an allergy': (
        Feature.health,
        Cast.mbeki,
        Cast.maya,
        'Edit allergies',
        'Allergies',
      ),
    };
    for (final MapEntry(key: name, value: (feature, who, arg, opens, title))
        in sheets.entries) {
      testWidgets(name, (tester) async {
        await _open(tester, s, feature, as: who, arg: arg);
        await _tap(tester, find.text(opens));
        final heading = find.text(title);
        final field = find.byType(TextField);
        // Nothing written, nothing to ask about.
        await tester.tapAt(const Offset(200, 20));
        await settle(tester, 900);
        expect(field, findsNothing);

        await _tap(tester, find.text(opens));
        await tester.enterText(field.last, 'Half a sentence');
        await settle(tester, 300);
        final at = tester.getRect(field.last);
        for (final (how, leave) in [
          ('beside', () => tester.tapAt(const Offset(200, 20))),
          ('back', () => tester.binding.handlePopRoute()),
          (
            'pulled down',
            () => tester.fling(heading, const Offset(0, 420), 1600),
          ),
          (
            'pulled down slowly',
            () => tester.timedDrag(
              heading,
              const Offset(0, 520),
              const Duration(milliseconds: 900),
            ),
          ),
        ]) {
          await leave();
          await settle(tester, 1200);
          expect(
            find.text('Leave without finishing?'),
            findsOneWidget,
            reason: how,
          );
          await _tap(tester, find.text('Keep writing'));
          expect(find.text('Half a sentence'), findsOneWidget, reason: how);
          expect(tester.getRect(field.last), at, reason: how);
        }
        await tester.tapAt(const Offset(200, 20));
        await settle(tester, 900);
        await _tap(tester, find.text('Leave'));
        expect(field, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('a topic typed for a meeting is not lost by going back', (
    tester,
  ) async {
    s.session
      ..signInAs(Cast.anita)
      ..pickChild(Cast.maya);
    await _open(tester, s, Feature.meetings, as: Cast.anita);
    await _tap(tester, find.text('Mr Okafor'));
    final free = s.family
        .slots(teacherId: Cast.okafor)
        .firstWhere((x) => !x.isBooked);
    final fmt = tester.element(find.text('Mr Okafor')).fmt;
    await _tap(tester, find.text(fmt.time(free.startsAt)));
    await tester.enterText(find.byType(TextField), 'Her science fair idea');
    await settle(tester, 300);
    await tester.binding.handlePopRoute();
    await settle(tester, 900);
    await _tap(tester, find.text('Keep writing'));
    expect(find.text('Her science fair idea'), findsOneWidget);
  });

  testWidgets('a message begun waits in its own conversation', (tester) async {
    final petrov = s.chat.openWith(Cast.okafor, Cast.petrov).id;
    final anita = s.chat.openWith(Cast.okafor, Cast.anita).id;
    final request = s.frontDesk
        .raise(
          title: 'Lights',
          details: '',
          area: TicketArea.building,
          raisedBy: Cast.okafor,
        )
        .id;
    String box() =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;
    for (final (feature, id, text) in [
      (Feature.chat, anita, 'Maya did very well in the lab today, and I'),
      (Feature.helpdesk, request, 'It went off in lesson 2'),
    ]) {
      await _open(tester, s, feature, as: Cast.okafor, arg: id);
      await tester.enterText(find.byType(TextField), text);
      await settle(tester, 300);
    }
    await _open(tester, s, Feature.chat, as: Cast.okafor, arg: petrov);
    expect(box(), isEmpty);
    // Someone else on the same phone.
    await _open(tester, s, Feature.chat, as: Cast.anita, arg: anita);
    expect(box(), isEmpty);
    await _open(tester, s, Feature.helpdesk, as: Cast.okafor, arg: request);
    expect(box(), 'It went off in lesson 2');

    await _open(tester, s, Feature.chat, as: Cast.okafor, arg: anita);
    expect(box(), 'Maya did very well in the lab today, and I');
    await _tap(
      tester,
      find.byWidgetPredicate((w) => w is Pressable && w.label == 'Send'),
    );
    expect(s.chat.thread(anita)!.last!.text, startsWith('Maya did very well'));
    await _open(tester, s, Feature.chat, as: Cast.okafor, arg: anita);
    expect(box(), isEmpty);
  });

  group('a double tap takes one step', () {
    Future<void> twice(WidgetTester tester, Finder button, int gap) async {
      final at = tester.getCenter(button);
      await tester.tapAt(at);
      await tester.pump();
      await tester.pump(Duration(milliseconds: gap));
      await tester.tapAt(at);
      await settle(tester, 1200);
    }

    for (final gap in [90, 250, 400]) {
      testWidgets('with a request, $gap ms apart', (tester) async {
        final id = s.frontDesk
            .raise(
              title: 'Lights',
              details: '',
              area: TicketArea.building,
              raisedBy: Cast.okafor,
            )
            .id;
        await _open(tester, s, Feature.helpdesk, as: Cast.mbeki, arg: id);
        await twice(tester, find.text('Take it on'), gap);
        expect(s.frontDesk.ticket(id)!.status, TicketStatus.working);
        await twice(tester, find.text('It is solved'), gap);
        expect(s.frontDesk.ticket(id)!.status, TicketStatus.solved);
        expect(
          [
            for (final a in s.inbox.forPerson(Cast.okafor))
              if (a.link == 'helpdesk:$id') a.title,
          ],
          ['Your request is solved', 'Someone is on it'],
        );
      });
    }

    testWidgets('into a club', (tester) async {
      await _open(tester, s, Feature.clubs, as: Cast.maya, arg: 'cl-robot');
      await twice(tester, find.text('Join the club'), 250);
      expect(s.community.club('cl-robot').memberIds, contains(Cast.maya));
      expect(find.text('Leave Robotics?'), findsNothing);
    });

    testWidgets('to an event', (tester) async {
      await _open(tester, s, Feature.calendar, as: Cast.maya, arg: 'ev-fair');
      await _tap(tester, find.text('Maybe'));
      await twice(tester, find.text('Going'), 250);
      expect(s.community.event('ev-fair')!.rsvps[Cast.maya], Rsvp.going);
    });
  });
}
