import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/app/people.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/community/community.dart';
import 'package:school_app/features/community/composer.dart';
import 'package:school_app/features/community/new_club_page.dart';
import 'package:school_app/features/community/new_event_page.dart';
import 'package:school_app/features/community/new_poll_page.dart';
import 'package:school_app/features/community/pinned_paper.dart';
import 'package:school_app/features/community/polls_page.dart';

import '../support/harness.dart';

Widget _build(Feature f, String? arg) => communityPages[f]!(arg);

void main() {
  setUpAll(loadAppFonts);

  testWidgets('chat: reading, writing and the message taking off', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, const _Home(Feature.chat));
    await settle(tester, 900);
    await shot(tester, 'chat-list');
    expect(s.chat.unread(Cast.maya), greaterThan(0));
    await tester.tap(find.text('8B Science'));
    await settle(tester, 900);
    await shot(tester, 'chat-thread');
    expect(s.chat.thread('ch-8b-science')!.unreadFor(Cast.maya), 0);

    await tester.enterText(find.byType(TextField), 'Packed them already!');
    await tester.pump();
    final send = find.descendant(
      of: find.byType(Composer),
      matching: find.byIcon(Symbols.send_rounded),
    );
    await tester.tap(send);
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 110));
      await shot(tester, 'chat-send-$i');
    }
    await settle(tester, 900);
    final last = s.chat.thread('ch-8b-science')!.last!;
    expect(last.text, 'Packed them already!');
    expect(last.senderId, Cast.maya);
    expect(find.text('Packed them already!'), findsOneWidget);
    expect(s.inbox.forPerson(Cast.okafor).first.link, 'chat:ch-8b-science');
    expect(tester.takeException(), isNull);
  });

  testWidgets('chat: start one with a person, and a group', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, const _Home(Feature.chat));
    await settle(tester, 700);
    await tester.tap(find.text('New message'));
    await settle(tester, 700);
    await tester.enterText(find.byType(TextField), 'petrov');
    await settle(tester, 300);
    await tester.tap(find.text('Mr Petrov'));
    await settle(tester, 1000);
    expect(find.text('Say hello'), findsOneWidget);
    expect(
      s.chat
          .threadsFor(Cast.maya)
          .any((t) => t.memberIds.contains(Cast.petrov)),
      isTrue,
    );
    await tester.tap(roundButton('Back'));
    await settle(tester, 700);

    await tester.tap(find.text('New message'));
    await settle(tester, 700);
    await tester.tap(find.text('Make a group'));
    await settle(tester, 400);
    final mates = find.byType(PersonTile);
    await tester.tap(mates.at(0));
    await settle(tester, 300);
    await tester.tap(mates.at(1));
    await settle(tester, 500);
    await shot(tester, 'chat-group');
    await tester.tap(find.text('Continue with 2 people'));
    await settle(tester, 600);
    await tester.enterText(find.byType(TextField).last, 'Volcano team');
    await tester.pump();
    await tester.tap(find.text('Start the group'));
    await settle(tester, 1200);
    final made = s.chat
        .threadsFor(Cast.maya)
        .firstWhere((t) => t.title == 'Volcano team');
    expect(made.memberIds, hasLength(3));
    expect(find.text('Volcano team'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a student cannot look up someone in another class', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    final other = s.directory.studentsIn('7A').first;
    await pumpPage(tester, s, _build(Feature.directory, other.id));
    await settle(tester, 300);
    expect(find.text('Nobody to show'), findsOneWidget);
  });

  testWidgets('notices: open one, and it is read', (tester) async {
    useScreen(tester, const Size(390, 1250));
    final s = demoSchool();
    final before = s.community.unreadNotices(Cast.maya);
    await pumpPage(tester, s, const _Home(Feature.notices));
    for (final ms in [150, 200, 300]) {
      await tester.pump(Duration(milliseconds: ms));
    }
    await shot(tester, 'notices-swing');
    await settle(tester, 1800);
    await shot(tester, 'notices');
    await tester.tap(find.text('Bring your goggles'));
    await settle(tester, 1500);
    await shot(tester, 'notice');
    expect(s.community.unreadNotices(Cast.maya), before - 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notices: a teacher writes one for a class', (tester) async {
    useScreen(tester, const Size(390, 1250));
    final s = demoSchool();
    await pumpPage(tester, s, const _Home(Feature.notices), role: Role.teacher);
    await settle(tester, 700);
    await tester.tap(find.text('New notice'));
    await settle(tester, 900);
    // An empty notice is refused, with a reason.
    await tester.tap(find.text('Post notice'));
    await settle(tester, 700);
    expect(find.text('Give it a title first.'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Bring a shoebox');
    await tester.enterText(fields.at(1), 'We are building pinhole cameras.');
    await settle(tester, 600);
    await shot(tester, 'notice-new');
    await tester.tap(find.text('Post notice'));
    await settle(tester, 2200);
    await shot(tester, 'notices-teacher');
    final mine = s.community
        .noticesFor(Cast.okafor)
        .firstWhere((n) => n.title == 'Bring a shoebox');
    expect(mine.audience.classIds, isNotEmpty);
    expect(mine.audience.roles, {Role.student, Role.parent});
    expect(find.text('Bring a shoebox'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('calendar: a day, an event, and saying you are coming', (
    tester,
  ) async {
    useScreen(tester, const Size(390, 1350));
    final s = demoSchool();
    await pumpPage(tester, s, const _Home(Feature.calendar));
    await settle(tester, 900);
    await shot(tester, 'calendar');
    await tester.tap(find.text('Science fair'));
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 260));
      await shot(tester, 'event-flip-$i');
    }
    await settle(tester, 1200);
    await tester.tap(find.text('Going'));
    await settle(tester, 700);
    await shot(tester, 'event');
    expect(s.community.event('ev-fair')!.rsvps[Cast.maya], Rsvp.going);
    await tester.tap(find.text('Add to my to-do list'));
    await settle(tester, 300);
    expect(
      s.learning.tasksFor(Cast.maya).any((t) => t.title == 'Science fair'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('calendar: the office adds an event', (tester) async {
    useScreen(tester, const Size(390, 1500));
    final s = demoSchool();
    await pumpPage(tester, s, const NewEventPage(), role: Role.admin);
    await settle(tester, 500);
    await tester.tap(find.text('Add to the calendar'));
    await settle(tester, 500);
    expect(find.text('Give the event a name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Book swap');
    await tester.enterText(find.byType(TextField).at(1), 'Library');
    await tester.pump();
    await shot(tester, 'event-new');
    await tester.tap(find.text('Add to the calendar'));
    await settle(tester, 700);
    final made = s.community
        .eventsFor(Cast.cho)
        .firstWhere((e) => e.title == 'Book swap');
    expect(made.place, 'Library');
    expect(made.endsAt.isAfter(made.startsAt), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('polls: results stay hidden until you vote', (tester) async {
    useScreen(tester, const Size(390, 1250));
    final s = demoSchool();
    await pumpPage(tester, s, const PollsPage());
    await settle(tester, 1500);
    await shot(tester, 'polls-before');
    expect(find.textContaining('Vote to see'), findsOneWidget);
    await tester.tap(find.text('Climbing'));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 180));
      await shot(tester, 'polls-vote-$i');
    }
    await settle(tester, 1200);
    await shot(tester, 'polls-after');
    final poll = s.community
        .pollsFor(Cast.maya)
        .firstWhere((p) => p.id == 'pl-club');
    expect(poll.votes[Cast.maya], 1);
    await tester.tap(find.text('Cooking'));
    await settle(tester, 900);
    expect(
      s.community
          .pollsFor(Cast.maya)
          .firstWhere((p) => p.id == 'pl-club')
          .votes[Cast.maya],
      2,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('polls: a new one needs two different choices', (tester) async {
    useScreen(tester, const Size(390, 1250));
    final s = demoSchool();
    await pumpPage(tester, s, const NewPollPage(), role: Role.admin);
    await settle(tester, 400);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Which mascot?');
    await tester.enterText(fields.at(1), 'Otter');
    await tester.tap(find.text('Send poll'));
    await settle(tester, 500);
    expect(find.text('Give people at least two choices.'), findsOneWidget);
    await tester.enterText(fields.at(2), 'otter');
    await settle(tester, 300);
    expect(find.text('Two choices are the same.'), findsOneWidget);
    await tester.enterText(fields.at(2), 'Heron');
    await settle(tester, 300);
    await tester.tap(find.text('Add a choice'));
    await settle(tester, 300);
    await shot(tester, 'poll-new');
    await tester.tap(find.text('Send poll'));
    await settle(tester, 700);
    final made = s.community
        .pollsFor(Cast.cho)
        .firstWhere((p) => p.question == 'Which mascot?');
    expect(made.options, ['Otter', 'Heron']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('clubs: joining sews the patch on', (tester) async {
    useScreen(tester, const Size(390, 1500));
    final s = demoSchool();
    await pumpPage(tester, s, const _Home(Feature.clubs));
    await settle(tester, 1200);
    await shot(tester, 'clubs');
    await tester.tap(find.text('Open studio'));
    await settle(tester, 900);
    await shot(tester, 'club-0');
    await tester.tap(find.text('Join the club'));
    for (var i = 1; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 330));
      await shot(tester, 'club-$i');
    }
    await settle(tester, 700);
    expect(s.community.club('cl-art').memberIds, contains(Cast.maya));
    await tester.tap(find.text('Leave the club'));
    await settle(tester, 600);
    await shot(tester, 'club-leave');
    await tester.tap(find.text('Leave'));
    await settle(tester, 900);
    expect(s.community.club('cl-art').memberIds, isNot(contains(Cast.maya)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('clubs: a full club cannot be joined', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, _build(Feature.clubs, 'cl-drama'));
    await settle(tester, 600);
    final before = s.community.club('cl-drama').memberIds.length;
    await tester.tap(find.text('This club is full'));
    await settle(tester, 300);
    expect(s.community.club('cl-drama').memberIds.length, before);
  });

  testWidgets('clubs: a teacher starts one', (tester) async {
    useScreen(tester, const Size(390, 1500));
    final s = demoSchool();
    await pumpPage(tester, s, const NewClubPage(), role: Role.teacher);
    await settle(tester, 500);
    await tester.enterText(find.byType(TextField).at(0), 'Film making');
    await tester.enterText(find.byType(TextField).at(1), 'Short, silly films.');
    await tester.tap(find.text('Open the club'));
    await settle(tester, 500);
    expect(find.text('Say where to go.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(2), 'Room 204');
    await tester.pump();
    await shot(tester, 'club-new');
    await tester.tap(find.text('Open the club'));
    await settle(tester, 500);
    final made = s.community.clubs.firstWhere((c) => c.name == 'Film making');
    expect(made.leadId, Cast.okafor);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lost and found: claim something, add something', (tester) async {
    useScreen(tester, const Size(390, 1250));
    final s = demoSchool();
    await pumpPage(tester, s, const _Home(Feature.lostFound));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'lost-swing');
    await settle(tester, 1800);
    await tester.tap(find.text('Blue water bottle'));
    await settle(tester, 700);
    await shot(tester, 'lost-item');
    await tester.tap(find.text('This is mine'));
    await settle(tester, 1800);
    await shot(tester, 'lost-claimed');
    expect(
      s.community.lostItems.firstWhere((i) => i.id == 'lost-1').claimedBy,
      Cast.maya,
    );
    await tester.tap(find.text('I found something'));
    await settle(tester, 700);
    await tester.tap(find.text('Hang it up'));
    await settle(tester, 300);
    expect(find.text('Say what you found.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Red umbrella');
    await tester.enterText(find.byType(TextField).at(1), 'Bike racks');
    await tester.pump();
    await tester.ensureVisible(find.text('Hang it up'));
    await tester.pump();
    await tester.tap(find.text('Hang it up'));
    await settle(tester, 1800);
    expect(find.text('Red umbrella'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('helpdesk: ask, take on, reply and solve', (tester) async {
    useScreen(tester, const Size(390, 1000));
    final s = demoSchool();
    await pumpPage(
      tester,
      s,
      const _Home(Feature.helpdesk),
      role: Role.frontDesk,
    );
    await settle(tester, 700);
    await shot(tester, 'helpdesk');
    await tester.tap(find.text('Lab 2 tap will not stop dripping'));
    await settle(tester, 900);
    await tester.tap(find.text('Take it on'));
    await settle(tester, 900);
    await tester.enterText(find.byType(TextField), 'A plumber comes at noon.');
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byIcon(Symbols.send_rounded),
      ),
    );
    await settle(tester, 900);
    await shot(tester, 'ticket');
    var t = s.frontDesk.ticket('tic-1')!;
    expect(t.status, TicketStatus.working);
    expect(t.replies.last.text, 'A plumber comes at noon.');
    await tester.tap(find.text('It is solved'));
    await settle(tester, 900);
    await shot(tester, 'ticket-solved');
    t = s.frontDesk.ticket('tic-1')!;
    expect(t.status, TicketStatus.solved);
    expect(
      s.inbox.forPerson(Cast.okafor).any((a) => a.link == 'helpdesk:tic-1'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('directory and a person', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    await pumpPage(tester, s, const _Home(Feature.directory));
    await settle(tester, 700);
    await shot(tester, 'directory');
    await tester.tap(find.text('Mr Okafor'));
    await settle(tester, 1000);
    await shot(tester, 'person');
    expect(find.textContaining('Teaching Grade 8B'), findsOneWidget);
    // Students do not see a teacher's phone number.
    expect(find.text('Call'), findsNothing);
    await tester.tap(find.text('Message'));
    await settle(tester, 900);
    expect(find.byType(Composer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a librarian is teaching, at the desk or away', (tester) async {
    useScreen(tester, Screens.phone);
    // Every Wednesday Ms Duarte has Reading in the first lesson.
    Future<void> open(DateTime at, {bool away = false}) async {
      final s = demoSchool(at);
      if (away) {
        s.leave.apply(
          personId: Cast.duarte,
          requestedBy: Cast.duarte,
          kind: LeaveKind.personal,
          from: dayOf(at),
          to: dayOf(at),
          reason: 'Moving house',
        );
        final id = s.leave.madeBy(Cast.duarte).first.id;
        s.leave.decide(id, approve: true);
      }
      await pumpPage(tester, s, appPages.build(Feature.directory, Cast.duarte));
      await settle(tester, 700);
    }

    final lesson = DateTime(2026, 3, 18, 8, 30);
    await open(lesson);
    expect(find.textContaining('Teaching Grade'), findsOneWidget);
    await open(DateTime(2026, 3, 18, 9, 30));
    expect(find.textContaining('Teaching Grade'), findsNothing);
    expect(find.textContaining('Free until'), findsNothing);
    await open(lesson, away: true);
    expect(find.text('Away today'), findsOneWidget);
  });

  testWidgets('tablet and dark pictures', (tester) async {
    useScreen(tester, const Size(834, 1194));
    final s = demoSchool();
    for (final f in [
      Feature.notices,
      Feature.calendar,
      Feature.clubs,
      Feature.lostFound,
    ]) {
      await pumpPage(
        tester,
        s,
        KeyedSubtree(key: ValueKey(f), child: _build(f, null)),
        role: Role.admin,
        brightness: Brightness.dark,
      );
      await settle(tester, 2200);
      await shot(tester, 'tablet-${f.name}');
      expect(tester.takeException(), isNull);
    }
    expect(find.byType(PinnedPaper), findsNothing);
  });
}

/// Opens a page the way the app does, so that pages it opens can go back to it.
class _Home extends StatelessWidget {
  const _Home(this.feature);

  final Feature feature;

  @override
  Widget build(BuildContext context) => _build(feature, null);
}
