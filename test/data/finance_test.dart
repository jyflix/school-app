import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  /// Maya's instalment, $1,350, not paid at all yet.
  const bill = 'inv-4-${Cast.maya}';

  List<String> news(String person) => [
    for (final a in s.inbox.forPerson(person)) a.title,
  ];
  Payment record(int amount, {String by = Cast.bell}) =>
      s.finance.pay(bill, amount: amount, method: PayMethod.cash, by: by);

  /// Every way of adding up what is owed says the same.
  void expectTotalsToAgree() {
    final all = s.finance.billedSince(DateTime(2000));
    expect(all.billed - all.paid, s.finance.outstanding);
    expect(s.finance.billed, all.billed);
    expect(s.finance.payments().fold(0, (sum, p) => sum + p.amount), all.paid);
  }

  group('a payment', () {
    test('that is undone leaves the bill and the totals as they were', () {
      final owed = s.finance.outstanding;
      final first = record(20000);
      final second = record(30000);
      s.finance.undoPayment(first.id);
      expect(s.finance.invoice(bill)!.paid, 30000);
      expect(s.finance.outstanding, owed - 30000);
      expect(s.finance.payments(invoiceId: bill), [second]);
      expectTotalsToAgree();
      // A second tap finds nothing to do.
      s.finance.undoPayment(first.id);
      expect(s.finance.invoice(bill)!.paid, 30000);
    });

    test('never gets a receipt number that was given out before', () {
      final ids = {for (final p in s.finance.payments()) p.id};
      for (var i = 0; i < 5; i++) {
        final p = record(1000);
        expect(ids.add(p.id), isTrue, reason: p.id);
        if (i.isEven) s.finance.undoPayment(p.id);
      }
      final last = record(1000);
      s.finance.undoPayment(last.id);
      // Not after the app was closed either.
      final saved = jsonDecode(jsonEncode(s.finance.toJson())) as Json;
      s = demoSchool()..finance.restore(saved);
      expect(record(1000).id, isNot(last.id));
    });

    test('a parent made is not the office\'s to undo', () {
      final p = record(20000, by: Cast.anita);
      expect(s.finance.isByOffice(p), isFalse);
      s.finance.undoPayment(p.id);
      expect(s.finance.invoice(bill)!.paid, 20000);
    });

    test('is only corrected for those who read of it', () {
      final before = news(Cast.anita);
      s.finance.undoPayment(record(20000).id);
      expect(news(Cast.anita), before);
      final p = record(20000);
      s.inbox.markAllRead(Cast.anita);
      s.finance.undoPayment(p.id);
      expect(news(Cast.anita), ['Payment taken back', ...before]);
    });

    test('in full takes away a reminder that no longer holds', () {
      s.finance.remind([bill]);
      expect(news(Cast.anita).first, 'Fee reminder for Maya');
      record(135000, by: Cast.anita);
      expect(news(Cast.anita), isNot(contains('Fee reminder for Maya')));
    });
  });

  group('a bill', () {
    test('can be taken back only while nothing is paid', () {
      final trip = 'inv-trip-${Cast.maya}';
      record(20000);
      s.finance.takeBack([bill, trip, trip, 'inv-gone']);
      expect(s.finance.invoice(bill), isNotNull);
      expect(s.finance.invoice(trip), isNull);
      expect(news(Cast.anita).where((t) => t == 'Bill taken back'), [
        'Bill taken back',
      ]);
      expectTotalsToAgree();
    });

    test('nobody has read of goes without a word', () {
      final before = news(Cast.anita);
      final sent = s.finance.issue(
        title: 'Swimming',
        lines: const [InvoiceLine('Pool', 4500)],
        classIds: const ['5A', '8B'],
        dueOn: addDays(s.clock.today, 10),
      );
      final maya = sent.firstWhere((i) => i.studentId == Cast.maya);
      expect(s.finance.sentWith(maya), sent);
      s.finance
        ..remind([maya.id])
        ..takeBack([for (final i in sent) i.id]);
      expect(news(Cast.anita), before);
      expectTotalsToAgree();
    });

    test('has its rest written off once part is paid, and not before', () {
      s.finance.writeOff(bill);
      expect(s.finance.invoice(bill)!.writtenOff, 0);
      record(35000);
      final owed = s.finance.outstanding;
      s.finance.writeOff(bill);
      final i = s.finance.invoice(bill)!;
      expect((i.balance, i.writtenOff, i.isPaid), (0, 100000, true));
      expect(s.finance.outstanding, owed - 100000);
      expect(s.finance.unpaidFor(Cast.maya).map((i) => i.id), [
        'inv-trip-${Cast.maya}',
      ]);
      expect(s.finance.canRemind(i), isFalse);
      expectTotalsToAgree();

      s.finance.undoWriteOff(bill);
      expect(s.finance.outstanding, owed);
      expectTotalsToAgree();
    });

    test('is owed in full again when its only payment was a mistake', () {
      final p = record(35000);
      s.finance.writeOff(bill);
      s.inbox.markAllRead(Cast.anita);
      s.finance.undoPayment(p.id);
      expect(s.finance.invoice(bill)!.balance, 135000);
      expect(news(Cast.anita).first, 'Payment taken back');
      expect(news(Cast.anita), isNot(contains('Nothing more to pay')));
      expectTotalsToAgree();
    });

    test('saved before any could be written off is read as it was', () {
      final old = s.finance.invoice(bill)!.toJson()
        ..remove('writtenOff')
        ..remove('batch');
      final i = Invoice.fromJson(old);
      expect((i.balance, i.writtenOff, i.batch), (135000, 0, null));
      s.finance.restore(s.finance.toJson()..remove('lastReceipt'));
      final ids = {for (final p in s.finance.payments()) p.id};
      expect(ids, isNot(contains(record(1000).id)));
    });
  });

  group('a reminder', () {
    /// What settles the bill for a moment, by mistake.
    final mistakes = <String, void Function()>{
      'paid in full': () =>
          s.finance.undoPayment(record(s.finance.invoice(bill)!.balance).id),
      'written off': () => s.finance
        ..writeOff(bill)
        ..undoWriteOff(bill),
    };
    Iterable<String> reminders() =>
        news(Cast.anita).where((t) => t.contains('reminder'));

    setUp(() => record(20000));

    for (final MapEntry(key: how, value: settle) in mistakes.entries) {
      test('nobody had read is forgotten when the bill is $how', () {
        s.finance.remind([bill]);
        settle();
        expect(reminders(), isEmpty);
        expect(s.finance.invoice(bill)!.remindedAt, isNull);
        s.finance.remind([bill]);
        expect(reminders(), hasLength(1));
      });

      test('somebody had read still counts when the bill is $how', () {
        s.finance.remind([bill]);
        s.inbox.markAllRead(Cast.anita);
        settle();
        expect(s.finance.wasReminded(s.finance.invoice(bill)!), isTrue);
        s.finance.remind([bill]);
        expect(reminders(), isEmpty);
      });
    }

    test('of today counts by itself, whoever read the one before', () {
      final (school, pass) = tickingSchool();
      s = school;
      s.finance.remind([bill]);
      s.inbox.markAllRead(Cast.anita);
      pass(const Duration(days: 7));
      s.finance.remind([bill]);
      s.finance.undoPayment(record(s.finance.invoice(bill)!.balance).id);
      expect(s.finance.canRemind(s.finance.invoice(bill)!), isTrue);
    });
  });

  group('pay', () {
    final march = DateTime(2026, 3);

    test('for someone who left is for the days they were here', () {
      s.directory.setActive(Cast.whitlock, active: false);
      final he = s.directory.staff(Cast.whitlock);
      expect(s.finance.unpaidMonths(staffId: he.id), [march]);
      expect(s.finance.unpaidStaff(DateTime(2026, 4)), isNot(contains(he)));
      final slip = s.finance.preview(he, march);
      expect(slip.gross, (he.monthlyPay * 17 / 31).round());

      final heard = news(he.id);
      expect(
        s.finance.runPayroll(march).map((p) => p.staffId),
        contains(he.id),
      );
      expect(s.finance.payslipsFor(he.id).first.gross, slip.gross);
      // They cannot sign in to read of it.
      expect(news(he.id), heard);
      expect(s.finance.unpaidMonths(), isEmpty);
    });

    test('for someone who joins late starts on that day', () {
      final she = s.directory.hire(
        name: 'Nadia Karim',
        role: Role.teacher,
        title: 'Supply teacher',
        phone: '555 0100',
        monthlyPay: 310000,
      );
      expect(FinanceStore.daysHere(she, march), 15);
      expect(s.finance.preview(she, march).gross, 150000);
      expect(s.finance.preview(she, DateTime(2026, 4)).gross, 310000);
      expect(FinanceStore.daysHere(she, DateTime(2026, 2)), 0);
    });

    test('that went out before someone left is not due again', () {
      s.finance.runPayroll(march);
      s.directory.setActive(Cast.whitlock, active: false);
      expect(s.finance.unpaidMonths(), isEmpty);
      s.directory.setActive(Cast.whitlock, active: true);
      expect(s.finance.unpaidMonths(), isEmpty);
    });

    test('for the rest of a month follows for someone who had not left', () {
      final full = s.finance.preview(s.directory.staff(Cast.whitlock), march);
      final everyone = s.finance
          .unpaidStaff(march)
          .fold(0, (sum, x) => sum + x.monthlyPay);
      s.directory.setActive(Cast.whitlock, active: false);
      s.finance.runPayroll(march);
      final part = s.finance.payslipsFor(Cast.whitlock).first;
      s.directory.setActive(Cast.whitlock, active: true);
      final he = s.directory.staff(Cast.whitlock);

      expect(s.finance.unpaidStaff(march), [he]);
      expect(s.finance.unpaidMonths(), [march]);
      expect(s.finance.unpaidMonths(staffId: Cast.okafor), isEmpty);
      final rest = s.finance.preview(he, march);
      expect(rest.gross, full.gross - part.gross);
      expect(rest.net, full.net - part.net);

      expect(s.finance.runPayroll(march).single.net, rest.net);
      expect(news(he.id).first, 'You have been paid');
      // One payslip for the month, with all of it, also after a restart.
      final saved = jsonDecode(jsonEncode(s.finance.toJson())) as Json;
      s.finance.restore(saved);
      final slip = s.finance.payslipsFor(he.id).first;
      expect((slip.month, slip.gross, slip.net), (march, full.gross, full.net));
      expect(s.finance.payslipsFor(he.id)[1].month, DateTime(2026, 2));
      expect(s.finance.payrollIn(march), everyone);
      expect(s.finance.unpaidMonths(), isEmpty);
      expect(s.finance.runPayroll(march), isEmpty);
    });

    test('for days after someone had left is not due, however often', () {
      s.directory.setActive(Cast.whitlock, active: false);
      s.finance.runPayroll(march);
      s.directory
        ..setActive(Cast.whitlock, active: true)
        ..setActive(Cast.whitlock, active: false);
      expect(s.finance.unpaidMonths(), isEmpty);
    });
  });
}
