import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/money/bits.dart';
import 'package:school_app/features/money/money.dart';
import 'package:school_app/features/money/money_pdf.dart';
import 'package:school_app/features/money/receipt.dart';

import '../support/harness.dart';

const _trip = 'inv-trip-stu-maya';
const _instalment = 'inv-4-stu-maya';

/// Tessa Ndlovu's bus pass, $180 and twelve days late.
const _late = 'inv-bus-stu-099';

/// Drags the slider on screen all the way across.
Future<void> slide(WidgetTester tester) async {
  final at = tester.getRect(find.byType(SlideAction));
  final finger = await tester.startGesture(at.topLeft + const Offset(30, 30));
  await finger.moveBy(const Offset(30, 0));
  await tester.pump(const Duration(milliseconds: 16));
  await finger.moveBy(Offset(at.width, 0));
  await tester.pump(const Duration(milliseconds: 16));
  await finger.up();
  await tester.pump();
}

/// A large amount. Its digits are separate widgets, so its text cannot be found.
Finder bigMoney(int cents) => find.byWidgetPredicate(
  (w) => w is BigMoney && w.cents == cents,
  description: 'a large amount of $cents cents',
);

Iterable<String> alerts(School s, String person) => [
  for (final a in s.inbox.forPerson(person)) a.title,
];

void main() {
  setUpAll(loadAppFonts);
  late School s;
  setUp(() => s = demoSchool());

  Future<void> open(
    WidgetTester tester,
    Feature feature, {
    required Role role,
    String? arg,
    bool calm = false,
    Size size = Screens.phone,
  }) async {
    useScreen(tester, size);
    await pumpPage(
      tester,
      s,
      feature == Feature.today
          ? const AccountantToday()
          : appPages.build(feature, arg),
      role: role,
      calm: calm,
    );
    await settle(tester);
  }

  group('A parent', () {
    testWidgets('pays a bill in full and gets a stamped receipt', (
      tester,
    ) async {
      await open(tester, Feature.fees, role: Role.parent);
      expect(bigMoney(138500), findsOneWidget);
      expect(find.text(r'$35 of it is due Friday.'), findsOneWidget);

      await tester.tap(find.text(r'Pay $35'));
      await settle(tester, 600);
      expect(find.text('Practice payment. No card is charged.'), findsOne);
      await slide(tester);
      expect(s.finance.invoice(_trip)!.isPaid, isTrue);
      final payment = s.finance.payments(invoiceId: _trip).single;
      expect((payment.amount, payment.method), (3500, PayMethod.card));
      expect(alerts(s, Cast.bell).first, 'Anita Fernandes paid');

      // The paper is still on its way out: no stamp and no buttons yet.
      await settle(tester, 900);
      expect(find.byType(Receipt), findsOne);
      expect(find.text('PAID'), findsNothing);
      await settle(tester, 2200);
      expect(find.text('PAID'), findsOne);
      expect(find.text('Larkfield School'), findsOne);
      expect(find.text(payment.id), findsOne);

      await tester.tap(find.text('Done'));
      await settle(tester, 900);
      expect(find.byType(Receipt), findsNothing);
      expect(bigMoney(135000), findsOneWidget);
      expect(find.text(r'Pay $35'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pays part of a bill', (tester) async {
      await open(tester, Feature.fees, role: Role.parent);
      await tester.tap(find.text(r'Pay $35'));
      await settle(tester, 600);
      await tester.tap(find.text('Part of it'));
      await settle(tester, 400);
      expect(find.text('Slide to pay'), findsOne);
      await tester.enterText(find.byType(TextField), '20');
      await tester.tap(find.text('Bank transfer'));
      await settle(tester, 300);
      expect(find.text(r'Slide to pay $20'), findsOne);
      await slide(tester);
      await settle(tester, 3200);
      expect(find.text('PART PAID'), findsOne);

      final bill = s.finance.invoice(_trip)!;
      expect((bill.paid, bill.balance), (2000, 1500));
      expect(s.finance.stateOf(bill), InvoiceState.partial);
      expect(
        s.finance.payments(invoiceId: _trip).single.method,
        PayMethod.bank,
      );
      await tester.tap(find.text('Done'));
      await settle(tester, 900);
      expect(find.text(r'$20 of $35 is paid'), findsOne);
      expect(find.text(r'Pay $15'), findsOne);
    });

    testWidgets('cannot pay more than is left', (tester) async {
      await open(tester, Feature.fees, role: Role.parent);
      await tester.tap(find.text(r'Pay $35'));
      await settle(tester, 600);
      await tester.tap(find.text('Part of it'));
      await settle(tester, 400);
      await tester.enterText(find.byType(TextField), '35.01');
      await settle(tester, 300);
      expect(
        find.text(r'That is more than the $35 left on this bill.'),
        findsOne,
      );
      await slide(tester);
      await settle(tester, 300);
      expect(s.finance.invoice(_trip)!.paid, 0);
      expect(s.finance.payments(invoiceId: _trip), isEmpty);
      expect(find.byType(Receipt), findsNothing);
    });

    testWidgets('gets the receipt at once with motion turned off', (
      tester,
    ) async {
      await open(tester, Feature.fees, role: Role.parent, calm: true);
      await tester.tap(find.text(r'Pay $35'));
      // A sheet that has just opened lets no touch in.
      await settle(tester, 400);
      await slide(tester);
      await tester.pump();
      expect(find.text('PAID'), findsOne);
      await tester.tap(find.text('Done'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Receipt), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sees each child, and an empty state once all is paid', (
      tester,
    ) async {
      await open(tester, Feature.fees, role: Role.parent);
      await tester.tap(find.text('Leo'));
      await settle(tester, 900);
      expect(bigMoney(120000), findsOneWidget);
      for (final i in s.finance.unpaidFor(Cast.leo)) {
        s.finance.pay(
          i.id,
          amount: i.balance,
          method: PayMethod.bank,
          by: Cast.anita,
        );
      }
      await settle(tester, 900);
      expect(bigMoney(0), findsOneWidget);
      expect(find.text('All paid'), findsOne);
      expect(find.text('A new bill for Leo will show up here.'), findsOne);
    });

    testWidgets('opens a bill and an earlier receipt from it', (tester) async {
      s.finance.pay(
        _trip,
        amount: 3500,
        method: PayMethod.card,
        by: Cast.anita,
      );
      await open(
        tester,
        Feature.fees,
        role: Role.parent,
        arg: _trip,
        size: const Size(390, 1200),
      );
      expect(find.text('Museum trip'), findsWidgets);
      expect(find.text('PAID'), findsOne);
      expect(find.text('Record a payment'), findsNothing);
      await tester.tap(find.text('Card'));
      await settle(tester, 1500);
      expect(find.byType(Receipt), findsOne);
      expect(find.text('Share receipt'), findsOne);
      await tester.tap(find.text('Done'));
      await settle(tester, 600);
      expect(find.byType(Receipt), findsNothing);
    });

    testWidgets('shares a receipt as a PDF', (tester) async {
      final calls = <MethodCall>[];
      const channel = MethodChannel('net.nfet.printing');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return 1;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final payment = s.finance.pay(
        _trip,
        amount: 2000,
        method: PayMethod.card,
        by: Cast.anita,
      );
      await open(tester, Feature.fees, role: Role.parent, arg: _trip);
      final page = tester.element(find.byType(PageFrame));
      final shared = await tester.runAsync(() => shareReceipt(page, payment));
      expect(shared, isTrue);
      final sent = calls.singleWhere((c) => c.method == 'sharePdf').arguments;
      expect((sent as Map)['name'], 'receipt-${payment.id}.pdf');
      final bytes = sent['doc'] as Uint8List;
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(4000));
    });
  });

  group('A link to a bill', () {
    testWidgets('opens it for the family and for the office', (tester) async {
      await open(tester, Feature.fees, role: Role.parent, arg: _instalment);
      expect(find.text(r'Pay $1,350'), findsOne);
      expect(find.text('Record a payment'), findsNothing);
    });

    testWidgets('opens it for the office', (tester) async {
      await open(tester, Feature.invoices, role: Role.accountant, arg: _late);
      expect(find.text('For Tessa Ndlovu, 7B'), findsOne);
      expect(find.text('Record a payment'), findsOne);
      expect(find.text('12 days late'), findsOne);
    });

    for (final (feature, role) in const [
      (Feature.fees, Role.parent),
      (Feature.invoices, Role.accountant),
    ]) {
      testWidgets('that is gone says so, for ${role.name}', (tester) async {
        await open(tester, feature, role: role, arg: 'inv-gone');
        expect(find.text('This bill is not here'), findsOne);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('of another family stays closed', (tester) async {
      await open(tester, Feature.fees, role: Role.parent, arg: _late);
      expect(find.text('This bill is not here'), findsOne);
      expect(find.textContaining('Tessa'), findsNothing);
    });
  });

  group('The office', () {
    testWidgets('records a payment, but never more than is left', (
      tester,
    ) async {
      await open(tester, Feature.invoices, role: Role.accountant, arg: _late);
      await tester.tap(find.text('Record a payment'));
      await settle(tester, 600);
      await tester.enterText(find.byType(TextField), '500');
      await tester.pump();
      await tester.tap(find.text(r'Record $500'));
      await settle(tester, 700);
      expect(find.text(r'Only $180 is left on this bill.'), findsOne);
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      await tester.tap(find.text('Record payment'));
      await settle(tester, 700);
      expect(find.text('Type how much was paid.'), findsOne);
      expect(s.finance.invoice(_late)!.paid, 0);

      await tester.enterText(find.byType(TextField), '100');
      await tester.tap(find.text('Bank transfer'));
      await tester.pump();
      await tester.tap(find.text(r'Record $100'));
      await settle(tester, 900);
      expect(find.byType(TextField), findsNothing);
      expect(s.finance.invoice(_late)!.paid, 10000);
      final payment = s.finance.payments(invoiceId: _late).single;
      expect(payment.method, PayMethod.bank);
      expect(payment.paidBy, Cast.bell);
      expect(bigMoney(8000), findsOneWidget);
      final parent = s.directory.guardiansOf('stu-099').single;
      expect(alerts(s, parent.id).first, 'Payment received');
    });

    testWidgets('reminds one family', (tester) async {
      await open(tester, Feature.invoices, role: Role.accountant, arg: _late);
      await tester.tap(find.text('Remind George'));
      await settle(tester, 600);
      expect(find.text('Reminded today'), findsOne);
      expect(s.finance.invoice(_late)!.remindedAt, tuesday);
      final parent = s.directory.guardiansOf('stu-099').single;
      expect(alerts(s, parent.id).first, 'Fee reminder for Tessa');
    });

    testWidgets('reminds several families together', (tester) async {
      await open(tester, Feature.invoices, role: Role.accountant);
      await tester.tap(roundButton('Choose several'));
      await settle(tester, 500);
      for (final bill in s.finance.overdue.take(2)) {
        final student = s.directory.student(bill.studentId);
        await tester.tap(find.text('${student.name}, ${student.classId}'));
        await settle(tester, 400);
      }
      await tester.tap(find.text('Remind 2 parents'));
      await settle(tester, 600);
      expect(find.text('2 reminders sent'), findsOne);
      expect(find.text('Reminded'), findsNWidgets(2));
      expect(
        s.finance.overdue.where((i) => i.remindedAt != null),
        hasLength(2),
      );
    });

    testWidgets('reminds everyone who is late from the Today page', (
      tester,
    ) async {
      await open(
        tester,
        Feature.today,
        role: Role.accountant,
        size: const Size(390, 1500),
      );
      final late = s.finance.overdue;
      expect(find.text('${late.length} bills overdue'), findsOne);
      await tester.tap(find.text('Remind ${late.length} parents'));
      await settle(tester, 600);
      expect(find.text('Everyone was reminded today'), findsOne);
      expect(s.finance.overdue.every((i) => i.remindedAt == tuesday), isTrue);
    });

    testWidgets('finds bills by class and by state', (tester) async {
      await open(tester, Feature.invoices, role: Role.accountant);
      expect(find.text('Overdue ${s.finance.overdue.length}'), findsOne);
      await tester.enterText(find.byType(TextField), '7b');
      await settle(tester, 400);
      expect(find.text('Tessa Ndlovu, 7B'), findsOne);
      expect(find.text('Astrid Mendoza, 7A'), findsNothing);
      await tester.enterText(find.byType(TextField), 'nobody');
      await settle(tester, 400);
      expect(find.text('Nothing found'), findsOne);
      await tester.enterText(find.byType(TextField), 'museum');
      await tester.ensureVisible(find.textContaining('Part paid'));
      await settle(tester, 400);
      await tester.tap(find.textContaining('Part paid'));
      await settle(tester, 400);
      final some = s.finance.invoices().where(
        (i) =>
            i.title == 'Museum trip' &&
            s.finance.stateOf(i) == InvoiceState.partial,
      );
      expect(find.text('Part paid ${some.length}'), findsOne);
    });

    testWidgets('sends a new bill to two classes', (tester) async {
      await open(tester, Feature.invoices, role: Role.accountant);
      final before = s.finance.invoices().length;
      await tester.tap(find.text('New bill'));
      await settle(tester, 900);
      expect(find.text('Give the bill a name'), findsOne);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Science fair kit');
      await tester.enterText(fields.at(1), 'Kit and materials');
      await tester.pump();
      expect(find.text('Finish the line you started'), findsOne);
      await tester.enterText(fields.at(2), '12.50');
      await tester.pump();

      Future<void> press(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.pump();
        await tester.tap(find.text(text));
        await settle(tester, 500);
      }

      await press('7A');
      await press('7B');
      expect(find.text('Choose when it is due'), findsOne);
      await press('Pick a day');
      await chooseDay(tester, DateTime(2026, 3, 27));

      final students = [
        ...s.directory.studentsIn('7A'),
        ...s.directory.studentsIn('7B'),
      ];
      expect(bigMoney(1250 * students.length), findsOneWidget);
      expect(find.text('Slide to send ${students.length} bills'), findsOne);
      expect(s.finance.invoices().length, before);
      await slide(tester);
      await settle(tester, 1200);

      final sent = s.finance.invoices().where(
        (i) => i.title == 'Science fair kit',
      );
      expect(
        {for (final i in sent) i.studentId},
        {for (final x in students) x.id},
      );
      expect(sent.every((i) => i.total == 1250), isTrue);
      expect(sent.first.dueOn, DateTime(2026, 3, 27));
      // Back on the list, looking at what has just gone out.
      expect(find.text('Due ${students.length}'), findsOne);
      expect(find.text('${students.length} bills sent'), findsOne);
      expect(tester.takeException(), isNull);
    });
  });

  group('Spending', () {
    testWidgets('is added once the form is right', (tester) async {
      await open(tester, Feature.spending, role: Role.accountant);
      final march = DateTime(2026, 3);
      final before = s.finance.spentIn(march);
      expect(bigMoney(before), findsOneWidget);
      await tester.tap(find.text('Add spending'));
      await settle(tester, 700);
      Future<void> press(Finder button) async {
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await settle(tester, 700);
      }

      await press(find.text('Add spending').last);
      for (final problem in const [
        'Say what was bought.',
        'Type how much it cost.',
        'Say which shop or company was paid.',
      ]) {
        expect(find.text(problem), findsOne);
      }
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Chess clocks');
      await tester.enterText(fields.at(1), '84,90');
      await tester.enterText(fields.at(2), 'Board House');
      await tester.pump();
      expect(find.text('Say what was bought.'), findsNothing);
      await press(find.text('Events'));
      await press(find.text(r'Add $84.90'));

      final added = s.finance
          .expenses(month: march)
          .singleWhere((e) => e.title == 'Chess clocks');
      expect(added.amount, 8490);
      expect(added.vendor, 'Board House');
      expect(added.category, ExpenseCategory.events);
      expect(added.recordedBy, Cast.bell);
      expect(bigMoney(before + 8490), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is deleted only after asking', (tester) async {
      await open(
        tester,
        Feature.spending,
        role: Role.admin,
        size: const Size(390, 1500),
      );
      final before = s.finance.spentIn(DateTime(2026, 3));
      Future<void> delete({required bool sure}) async {
        await tester.tap(find.text('Goggles for Lab 2'));
        await settle(tester, 600);
        await tester.tap(find.text('Delete'));
        await settle(tester, 600);
        expect(find.text('Delete this entry?'), findsOne);
        await tester.tap(find.text(sure ? 'Delete entry' : 'Keep it'));
        await settle(tester, 900);
      }

      await delete(sure: false);
      expect(find.text('Goggles for Lab 2'), findsOne);
      await delete(sure: true);
      expect(find.text('Goggles for Lab 2'), findsNothing);
      expect(
        s.finance.expenses().where((e) => e.title == 'Goggles for Lab 2'),
        isEmpty,
      );
      expect(bigMoney(before - 31200), findsOneWidget);
    });

    testWidgets('can be looked at a month and a kind at a time', (
      tester,
    ) async {
      await open(
        tester,
        Feature.spending,
        role: Role.accountant,
        size: const Size(390, 1500),
      );
      await tester.tap(roundButton('Earlier month'));
      await settle(tester, 900);
      expect(find.text('February'), findsOne);
      expect(bigMoney(s.finance.spentIn(DateTime(2026, 2))), findsOneWidget);
      await tester.tap(roundButton('Later month'));
      await settle(tester, 900);
      await tester.tap(find.text('Utilities').first);
      await settle(tester, 500);
      expect(find.text('Electricity'), findsOne);
      expect(find.text('Diesel, three buses'), findsNothing);
      await tester.tap(find.text('Show all'));
      await settle(tester, 500);
      expect(find.text('Diesel, three buses'), findsOne);
    });
  });

  testWidgets('The report leads to the bills of a class', (tester) async {
    await open(
      tester,
      Feature.financeReport,
      role: Role.accountant,
      size: const Size(390, 2400),
    );
    final lead = tester
        .widget<Text>(find.textContaining('has the most to come'))
        .data!
        .split(' has')
        .first;
    await tester.tap(find.text(lead));
    await settle(tester, 900);
    expect(
      find.widgetWithText(TextField, lead.replaceFirst('Grade ', '')),
      findsOne,
    );
    expect(tester.takeException(), isNull);
  });

  test('Amounts are read the way people type them', () {
    for (final (typed, cents) in const [
      ('12', 1200),
      ('12.5', 1250),
      ('12.50', 1250),
      ('12,50', 1250),
      ('1,200', 120000),
      ('1,200.50', 120050),
      ('1.200,50', 120050),
      (' 7 ', 700),
      ('0', 0),
      ('', null),
      ('.', null),
      ('1.2.3', null),
      ('12.345.6', null),
    ]) {
      expect(parseMoney(typed), cents, reason: '"$typed"');
    }
    expect(typedMoney(135000), '1350');
    expect(typedMoney(420), '4.20');
  });

  test('The totals of a term cover only bills sent since it began', () {
    final (:billed, :paid) = s.finance.billedSince(s.attendance.termStart);
    expect((billed, paid), (40913500, 31821500));
    final all = s.finance.billedSince(DateTime(2000));
    expect(all.billed, s.finance.billed);
    expect(all.billed - all.paid, s.finance.outstanding);
    expect(s.finance.billedSince(DateTime(2100)), (billed: 0, paid: 0));
  });
}
