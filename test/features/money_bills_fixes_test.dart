import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/money/accountant_today.dart';
import 'package:school_app/features/money/bits.dart';
import 'package:school_app/features/money/slip.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

/// Ishaan Ibrahim's instalment, half paid and late. Adam Ibrahim is his only
/// contact.
const _ishaan = 'stu-041', _adam = 'par-041';
const _half = 'inv-3-$_ishaan';

/// Tessa Ndlovu's bus pass, $180, late and not paid at all.
const _bus = 'inv-bus-stu-099';

void main() {
  setUpAll(loadAppFonts);

  /// A large amount. Its digits are separate widgets, so its text cannot be
  /// found.
  Finder bigMoney(int cents) => find.byWidgetPredicate(
    (w) => w is BigMoney && w.cents == cents,
    description: 'a large amount of $cents cents',
  );

  /// A line on a slip of paper.
  Finder line(String name, String value) => find.byWidgetPredicate(
    (w) => w is SlipLine && w.label == name && w.value == value,
    description: 'the line "$name $value"',
  );

  List<String> news(School s, String person) => [
    for (final a in s.inbox.forPerson(person)) a.title,
  ];

  const looks = [
    ('light', Size(390, 1500), 1.0, Brightness.light),
    ('dark', Size(390, 1500), 1.0, Brightness.dark),
    ('small', Size(320, 2600), 1.6, Brightness.light),
  ];

  testWidgets('a class in the money report leads to all it has to pay', (
    tester,
  ) async {
    final s = demoSchool();
    // 5A has nothing overdue, 7B has bills of every kind.
    for (final c in ['5A', '7B']) {
      await openPage(
        tester,
        s,
        Feature.financeReport,
        as: Cast.bell,
        size: const Size(390, 5000),
      );
      await press(tester, find.text(s.directory.classById(c).label), 2200);
      expect(find.text('Nothing found'), findsNothing, reason: c);
      final owed = s.finance.invoices(classId: c).where((i) => !i.isPaid);
      for (final i in owed) {
        expect(
          find.text('${s.directory.nameOf(i.studentId)}, $c'),
          findsWidgets,
          reason: '$c ${i.title}',
        );
      }
      await shot(tester, '26-$c');
    }
  });

  group('a family that has left with bills to pay', () {
    School left() => demoSchool()
      ..directory.setActive(_ishaan, active: false)
      ..directory.setActive(_adam, active: false);

    testWidgets('can still be found and called about them', (tester) async {
      for (final (tag, size, scale, brightness) in looks) {
        final s = left();
        await openPage(
          tester,
          s,
          Feature.invoices,
          arg: _half,
          as: Cast.bell,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        expect(find.text('Adam Ibrahim'), findsOne);
        expect(
          find.textContaining(s.directory.guardian(_adam).phone),
          findsOne,
        );
        expect(roundButton('Email Adam'), findsOne);
        // A reminder would reach nobody.
        expect(find.textContaining('Remind'), findsNothing);
        expect(button('Call Adam'), findsOne);
        await shot(tester, '21-bill-$tag');

        await openPage(
          tester,
          s,
          Feature.people,
          arg: _ishaan,
          as: Cast.cho,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        await tester.ensureVisible(find.text('Adam Ibrahim'));
        await shot(tester, '21-person-$tag');
        await press(tester, find.text('Adam Ibrahim'), 2200);
        expect(button('Email'), findsOne);
        await shot(tester, '21-parent-$tag');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('are not sent reminders nobody can read', (tester) async {
      final s = left();
      final heard = news(s, _adam).length;
      s.finance.remind([_half]);
      expect(news(s, _adam), hasLength(heard));
      expect(s.finance.invoice(_half)!.remindedAt, isNull);

      final late = s.finance.overdue.length;
      s.session.signInAs(Cast.bell);
      useScreen(tester, const Size(390, 1500));
      await pumpPage(tester, s, const AccountantToday());
      await settle(tester);
      expect(find.text('$late bills overdue'), findsOne);
      await shot(tester, '21-today');
      await press(tester, button('Remind ${late - 1} parents'));
      expect(find.text('Everyone was reminded today'), findsNothing);
      expect(
        find.text('Everyone who can sign in was reminded today'),
        findsOne,
      );
      await shot(tester, '21-today-after');
    });

    testWidgets('are asked about before they are marked as left', (
      tester,
    ) async {
      final s = demoSchool();
      await openPage(tester, s, Feature.people, arg: _ishaan, as: Cast.cho);
      await press(tester, button('Mark as left'));
      final owed = s.finance
          .unpaidFor(_ishaan)
          .fold(0, (sum, i) => sum + i.balance);
      expect(
        find.textContaining('still have \$${owed ~/ 100} in fees to pay'),
        findsOne,
      );
      await shot(tester, '21-ask');
    });
  });

  testWidgets('a parent who stays still sees the bills of a child who left', (
    tester,
  ) async {
    final s = demoSchool();
    s.directory.setActive(Cast.maya, active: false);
    final owed = [
      ...s.finance.unpaidFor(Cast.maya),
      ...s.finance.unpaidFor(Cast.leo),
    ];
    for (final (tag, size, scale, brightness) in looks) {
      await openPage(
        tester,
        s,
        Feature.fees,
        as: Cast.anita,
        size: size,
        textScale: scale,
        brightness: brightness,
      );
      expect(bigMoney(owed.fold(0, (sum, i) => sum + i.balance)), findsOne);
      expect(find.text('For Maya'), findsNWidgets(2));
      expect(find.text('Museum trip'), findsOne);
      await shot(tester, '21-fees-$tag');
      expect(tester.takeException(), isNull);
    }
    s.finance.pay(
      'inv-trip-${Cast.maya}',
      amount: 3500,
      method: PayMethod.card,
      by: Cast.anita,
    );
    await settle(tester);
    expect(find.text('For Maya. Paid today, Card'), findsOne);
  });

  group('a bill sent by mistake', () {
    testWidgets('is taken back, and its family hears once', (tester) async {
      final s = demoSchool();
      final owed = s.finance.outstanding;
      final (:billed, :paid) = s.finance.billedSince(s.attendance.termStart);
      for (final (tag, size, scale, brightness) in looks) {
        await openPage(
          tester,
          s,
          Feature.invoices,
          arg: _bus,
          as: Cast.bell,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        await tester.ensureVisible(button('Take this bill back'));
        await shot(tester, '22-bill-$tag');
      }
      await press(tester, button('Take this bill back'));
      await shot(tester, '22-ask');
      await press(tester, button('Take this bill back').last);
      expect(s.finance.invoice(_bus), isNull);
      expect(s.finance.outstanding, owed - 18000);
      expect(s.finance.billedSince(s.attendance.termStart), (
        billed: billed - 18000,
        paid: paid,
      ));
      expect(news(s, 'par-099').where((t) => t == 'Bill taken back'), [
        'Bill taken back',
      ]);
      await openPage(tester, s, Feature.fees, as: 'par-099');
      expect(find.text('Bus pass, Term 2'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    /// Fills in a bill for 8B as far as the slider.
    Future<void> write(WidgetTester tester, School s, String title) async {
      await press(tester, find.text('New bill'), 1500);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), title);
      await tester.enterText(fields.at(1), 'Tickets');
      await tester.enterText(fields.at(2), '25');
      await press(tester, find.text('8B'));
      await press(tester, find.text('Pick a day'));
      await chooseDay(tester, DateTime(2026, 3, 27));
    }

    testWidgets('to a class that has it already is noticed, and undone', (
      tester,
    ) async {
      final s = demoSchool();
      final owed = s.finance.outstanding;
      final heard = news(s, Cast.anita);
      await openPage(
        tester,
        s,
        Feature.invoices,
        as: Cast.bell,
        size: const Size(390, 1500),
      );
      await write(tester, s, 'Theatre trip');
      expect(find.textContaining('8B already has a bill'), findsNothing);
      tester.widget<MoneySlide>(find.byType(MoneySlide)).onDone!();
      await settle(tester, 1200);
      final each = s.directory.studentsIn('8B').length;
      expect(s.finance.outstanding, owed + each * 2500);
      await settle(tester, 6000);

      await write(tester, s, 'theatre trip ');
      expect(
        find.textContaining('8B already has a bill called theatre trip'),
        findsOne,
      );
      await shot(tester, '22-twice');
      tester.widget<MoneySlide>(find.byType(MoneySlide)).onDone!();
      await settle(tester, 1200);
      expect(s.finance.outstanding, owed + each * 5000);
      await shot(tester, '22-sent');
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(s.finance.outstanding, owed + each * 2500);
      // One of the two is left, and nobody hears of the other.
      expect(news(s, Cast.anita), ['New invoice: Theatre trip', ...heard]);
    });

    testWidgets('to a whole class can be taken back from all of them later', (
      tester,
    ) async {
      final s = demoSchool();
      final before = {for (final i in s.finance.invoices()) i.id};
      final sent = s.finance.issue(
        title: 'Theatre trip',
        lines: const [InvoiceLine('Tickets', 2500)],
        classIds: ['8B'],
        dueOn: DateTime(2026, 3, 27),
      );
      final maya = sent.firstWhere((i) => i.studentId == Cast.maya);
      final payer = sent.firstWhere((i) => i.studentId != Cast.maya);
      s.finance.pay(
        payer.id,
        amount: 2500,
        method: PayMethod.card,
        by: s.directory.guardiansOf(payer.studentId).first.id,
      );
      for (final (tag, size, scale, brightness) in looks) {
        await openPage(
          tester,
          s,
          Feature.invoices,
          arg: maya.id,
          as: Cast.bell,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        await press(tester, button('Take this bill back'));
        await shot(tester, '22-all-$tag');
      }
      await press(tester, button('Take back all ${sent.length - 1}'));
      // What has been paid stays.
      expect(
        {for (final i in s.finance.invoices()) i.id},
        {...before, payer.id},
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the rest of a bill is written off, and all pages agree', (
    tester,
  ) async {
    final s = demoSchool();
    final owed = s.finance.outstanding;
    await openPage(tester, s, Feature.invoices, arg: _half, as: Cast.bell);
    expect(button('Take this bill back'), findsNothing);
    await press(tester, button('Write off the rest'));
    await shot(tester, '22-write-off');
    await press(tester, button(r'Write off $600'), 2200);
    expect(s.finance.outstanding, owed - 60000);
    final all = s.finance.billedSince(DateTime(2000));
    expect(all.billed - all.paid, s.finance.outstanding);
    for (final (tag, size, scale, brightness) in looks) {
      for (final (feature, who) in [
        (Feature.invoices, Cast.bell),
        (Feature.fees, _adam),
      ]) {
        await openPage(
          tester,
          s,
          feature,
          arg: _half,
          as: who,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        expect(find.text(r'Settled, $600 written off'), findsOne);
        expect(line('Written off', r'$600'), findsOne);
        expect(line('Left to pay', r'$0'), findsOne);
        await shot(tester, '22-off-${feature.name}-$tag');
      }
    }
    // The receipt keeps saying what was owed on the day, and what came of it.
    final paid = s.finance.payments(invoiceId: _half).single;
    await press(tester, find.textContaining(paid.id));
    expect(line('Written off later', r'$600'), findsOne);
    await shot(tester, '22-off-receipt');

    await openPage(tester, s, Feature.fees, as: _adam);
    expect(find.textContaining(r'$600 written off'), findsOne);
    await shot(tester, '22-off-fees');
    expect(news(s, _adam).first, 'Nothing more to pay');
    s.inbox.markAllRead(_adam);

    await openPage(tester, s, Feature.invoices, arg: _half, as: Cast.bell);
    await press(tester, button('Ask for the rest after all'));
    await press(tester, button('Ask for the rest'), 2200);
    expect(s.finance.outstanding, owed);
    expect(news(s, _adam).first, 'Not written off after all');
    expect(news(s, _adam), isNot(contains('Nothing more to pay')));
    expect(button('Write off the rest'), findsOne);
  });

  testWidgets('a payment typed wrong at the office can be undone', (
    tester,
  ) async {
    final s = demoSchool();
    final owed = s.finance.outstanding;
    final today = s.finance.collectedOn(s.clock.today);
    Future<void> record(String amount) async {
      await press(tester, button('Record a payment'));
      await tester.enterText(find.byType(TextField), amount);
      await tester.pump();
      await press(tester, button('Record \$$amount'), 900);
    }

    await openPage(
      tester,
      s,
      Feature.invoices,
      arg: _half,
      as: Cast.bell,
      size: const Size(390, 1500),
    );
    await record('60');
    expect(s.finance.outstanding, owed - 6000);
    await shot(tester, '22-recorded');
    // At once, from the message.
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(s.finance.outstanding, owed);
    expect(s.finance.collectedOn(s.clock.today), today);
    expect(news(s, _adam), isEmpty);
    expect(bigMoney(60000), findsOne);

    // Or later, from its receipt. What a parent paid is not the office's.
    await record('60');
    s.inbox.markAllRead(_adam);
    await press(tester, find.text('Cash'));
    await shot(tester, '22-receipt');
    await press(tester, button('Take this payment back'));
    await shot(tester, '22-undo');
    await press(tester, button('Take it back'));
    expect(s.finance.outstanding, owed);
    expect(news(s, _adam), ['Payment taken back']);
    await press(
      tester,
      find.textContaining(s.finance.payments(invoiceId: _half).single.id),
    );
    expect(button('Done'), findsOne);
    expect(button('Take this payment back'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
