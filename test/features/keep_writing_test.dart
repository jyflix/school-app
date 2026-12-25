import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/add_person.dart';
import 'package:school_app/features/admin/enquiry_form.dart';
import 'package:school_app/features/community/new_club_page.dart';
import 'package:school_app/features/community/new_event_page.dart';
import 'package:school_app/features/community/new_notice_page.dart';
import 'package:school_app/features/community/new_poll_page.dart';
import 'package:school_app/features/desks/add_book.dart';
import 'package:school_app/features/desks/sign_in.dart';
import 'package:school_app/features/family/gate_pass_form.dart';
import 'package:school_app/features/family/leave_form.dart';
import 'package:school_app/features/family/slip_new.dart';
import 'package:school_app/features/family/visit_form.dart';
import 'package:school_app/features/homework/set_form.dart';
import 'package:school_app/features/learning/quiz_builder.dart';
import 'package:school_app/features/money/new_bill.dart';
import 'package:school_app/features/progress/exam_form.dart';

import '../support/harness.dart';

void main() {
  final forms = <String, (Role, Widget)>{
    'a notice': (Role.teacher, const NewNoticePage()),
    'an event': (Role.admin, const NewEventPage()),
    'a poll': (Role.teacher, const NewPollPage()),
    'a club': (Role.teacher, const NewClubPage()),
    'a bill': (Role.accountant, const NewBillPage()),
    'a person': (Role.admin, const AddPersonPage()),
    'an enquiry': (Role.frontDesk, const EnquiryForm()),
    'an exam': (Role.admin, const ExamForm()),
    'a book': (Role.librarian, const AddBookPage()),
    'time off': (Role.parent, const LeaveForm()),
    'a gate pass': (Role.parent, const GatePassForm()),
    'a visit to the sick bay': (Role.frontDesk, const VisitForm()),
    'a permission slip': (Role.teacher, const NewSlip()),
    'a visitor': (Role.frontDesk, const SignInPage(place: 'the front desk')),
    'homework': (Role.teacher, const SetForm()),
    'a quiz': (Role.teacher, const QuizBuilder()),
  };

  for (final MapEntry(key: name, value: (role, form)) in forms.entries) {
    testWidgets('a half-written form is not thrown away: $name', (
      tester,
    ) async {
      useScreen(tester, Screens.phone);
      final school = demoSchool();
      await pumpPage(
        tester,
        school,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: AppButton('Open', onPressed: () => context.push(form)),
            ),
          ),
        ),
        role: role,
      );
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await settle(tester, 900);
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await settle(tester, 900);
      }

      // Nothing written, nothing to ask about.
      await open();
      await back();
      expect(find.text('Open'), findsOneWidget);

      await open();
      // Nobody can type in a box that is folded away.
      final field = find
          .byElementPredicate(
            (e) =>
                e.widget is TextField &&
                (e.findAncestorWidgetOfExactType<Unfold>()?.open ?? true),
          )
          .first;
      await tester.ensureVisible(field);
      await tester.enterText(field, 'Something half written');
      await settle(tester, 400);
      await back();
      expect(find.text('Open'), findsNothing);
      await tester.tap(find.textContaining('Keep ').last);
      await settle(tester, 700);
      expect(find.text('Something half written'), findsWidgets);

      await back();
      await tester.tap(find.text('Leave'));
      await settle(tester, 900);
      expect(find.text('Open'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
