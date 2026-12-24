import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/community/community.dart';
import 'package:school_app/features/community/new_chat_page.dart';
import 'package:school_app/features/community/new_club_page.dart';
import 'package:school_app/features/community/new_event_page.dart';
import 'package:school_app/features/community/new_notice_page.dart';
import 'package:school_app/features/community/new_poll_page.dart';

import '../support/harness.dart';

/// Every page of the area with the arguments that open it.
final _pages = <(Feature, String?)>[
  (Feature.chat, null),
  (Feature.chat, 'ch-8b-science'),
  (Feature.notices, null),
  (Feature.notices, 'nt-fair'),
  (Feature.calendar, null),
  (Feature.calendar, 'ev-fair'),
  (Feature.calendar, 'ev-closed'),
  (Feature.polls, null),
  (Feature.clubs, null),
  (Feature.clubs, 'cl-garden'),
  (Feature.clubs, 'cl-drama'),
  (Feature.lostFound, null),
  (Feature.helpdesk, null),
  (Feature.helpdesk, 'tic-2'),
  (Feature.directory, null),
  (Feature.directory, Cast.okafor),
  (Feature.directory, Cast.maya),
];

Widget _build(Feature f, String? arg) => communityPages[f]!(arg);

void main() {
  setUpAll(loadAppFonts);

  for (final role in Role.values) {
    testWidgets('every page as ${role.name}', (tester) async {
      useScreen(tester, Screens.phone);
      final s = demoSchool();
      for (final (f, arg) in _pages) {
        await pumpPage(
          tester,
          s,
          KeyedSubtree(key: ValueKey('$f$arg'), child: _build(f, arg)),
          role: role,
        );
        await settle(tester, 700);
        expect(tester.takeException(), isNull, reason: '${f.name} $arg');
      }
    });

    testWidgets('small, dark and large text as ${role.name}', (tester) async {
      useScreen(tester, Screens.small);
      final s = demoSchool();
      final forms = <(String, Widget)>[
        ('new chat', const NewChatPage()),
        if (role != Role.student && role != Role.parent) ...[
          ('new notice', const NewNoticePage()),
          ('new event', const NewEventPage()),
          ('new poll', const NewPollPage()),
          ('new club', const NewClubPage()),
        ],
      ];
      for (final (name, page) in [
        for (final (f, arg) in _pages) ('${f.name} $arg', _build(f, arg)),
        ...forms,
      ]) {
        await pumpPage(
          tester,
          s,
          KeyedSubtree(key: ValueKey(name), child: page),
          role: role,
          brightness: Brightness.dark,
          textScale: 1.6,
        );
        await settle(tester, 500);
        expect(tester.takeException(), isNull, reason: name);
        // Whatever is further down has to fit as well.
        final list = find.byType(Scrollable).hitTestable();
        for (var i = 0; i < 6 && list.evaluate().isNotEmpty; i++) {
          await tester.drag(list.first, const Offset(0, -420));
          await tester.pump(const Duration(milliseconds: 60));
        }
        expect(tester.takeException(), isNull, reason: '$name, scrolled');
      }
    });
  }

  testWidgets('every page without motion', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    for (final (f, arg) in _pages) {
      await pumpPage(
        tester,
        s,
        KeyedSubtree(key: ValueKey('$f$arg'), child: _build(f, arg)),
        role: Role.teacher,
        calm: true,
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull, reason: '${f.name} $arg');
    }
  });

  testWidgets('links to things that are gone say so', (tester) async {
    useScreen(tester, Screens.phone);
    final s = demoSchool();
    for (final f in communityPages.keys) {
      if (f == Feature.polls || f == Feature.lostFound) continue;
      await pumpPage(
        tester,
        s,
        KeyedSubtree(key: ValueKey(f), child: _build(f, 'no-such-id')),
      );
      await settle(tester, 300);
      expect(tester.takeException(), isNull, reason: f.name);
      expect(find.byType(EmptyState), findsOneWidget, reason: f.name);
    }
    // Someone else's conversation is not shown either.
    await pumpPage(
      tester,
      s,
      KeyedSubtree(
        key: const ValueKey('private'),
        child: _build(Feature.chat, 'ch-cho-bell'),
      ),
    );
    await settle(tester, 300);
    expect(find.text('This conversation is not here'), findsOneWidget);
  });
}
