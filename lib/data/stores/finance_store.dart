import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../models/models.dart';
import 'directory_store.dart';
import 'inbox_store.dart';
import 'store.dart';

/// Money in and money out. Every amount is in minor units (cents).
class FinanceStore extends SchoolStore {
  FinanceStore(
    super.clock, {
    required this.directory,
    required this.inbox,
    required List<Invoice> invoices,
    required List<Payment> payments,
    required List<Expense> expenses,
    required List<Payslip> payslips,
  }) : _invoices = {for (final i in invoices) i.id: i},
       _payments = [...payments],
       _lastReceipt = _newestReceipt(payments),
       _expenses = [...expenses],
       _payslips = [...payslips];

  final DirectoryStore directory;
  final InboxStore inbox;

  Map<String, Invoice> _invoices;
  List<Payment> _payments;

  /// The number on the last receipt given out. None is given out twice, not even
  /// after its payment has been undone.
  int _lastReceipt;
  List<Expense> _expenses;
  List<Payslip> _payslips;

  static int _newestReceipt(List<Payment> payments) => payments.fold(
    100000,
    (top, p) => math.max(top, int.tryParse(p.id.substring(1)) ?? 0),
  );

  String get _accountant => directory.firstWithRole(Role.accountant).id;

  /// The parents who can sign in to read about a bill.
  Set<String> _family(Invoice i) => {
    for (final g in directory.guardiansOf(i.studentId)) g.id,
  };

  /// A bill in the middle of a sentence to its family.
  String _nameOf(Invoice i) =>
      '${i.title} for ${directory.student(i.studentId).firstName}';

  void _put(Invoice i) => commit(() => _invoices = {..._invoices, i.id: i});

  // Invoices -----------------------------------------------------------------

  Invoice? invoice(String id) => _invoices[id];

  /// All invoices, soonest due first, optionally for one student or class.
  List<Invoice> invoices({String? studentId, String? classId}) =>
      _invoices.values.where((i) {
        if (studentId != null && i.studentId != studentId) return false;
        if (classId == null) return true;
        final s = directory.find(i.studentId);
        return s is Student && s.classId == classId;
      }).toList()..sort((a, b) => a.dueOn.compareTo(b.dueOn));

  List<Invoice> unpaidFor(String studentId) =>
      invoices(studentId: studentId).where((i) => !i.isPaid).toList();

  InvoiceState stateOf(Invoice i) => i.stateAt(now);

  List<Invoice> get overdue =>
      invoices().where((i) => stateOf(i) == InvoiceState.overdue).toList();

  /// Still owed across the school.
  int get outstanding =>
      _invoices.values.fold(0, (sum, i) => sum + (i.isPaid ? 0 : i.balance));
  int get billed => _invoices.values.fold(0, (sum, i) => sum + i.asked);

  /// What the bills sent since [start] add up to, without anything written off,
  /// and how much of that has come in.
  ({int billed, int paid}) billedSince(DateTime start) {
    final recent = _invoices.values.where((i) => !i.issuedOn.isBefore(start));
    return (
      billed: recent.fold(0, (sum, i) => sum + i.asked),
      paid: recent.fold(0, (sum, i) => sum + i.paid),
    );
  }

  // Payments -----------------------------------------------------------------

  /// Newest first.
  List<Payment> payments({String? invoiceId, String? studentId}) =>
      _payments
          .where(
            (p) =>
                (invoiceId == null || p.invoiceId == invoiceId) &&
                (studentId == null ||
                    _invoices[p.invoiceId]?.studentId == studentId),
          )
          .toList()
        ..sort((a, b) => b.paidAt.compareTo(a.paidAt));

  int collectedOn(DateTime date) => _payments
      .where((p) => sameDay(p.paidAt, date))
      .fold(0, (sum, p) => sum + p.amount);

  int collectedIn(DateTime month) => _payments
      .where(
        (p) => p.paidAt.year == month.year && p.paidAt.month == month.month,
      )
      .fold(0, (sum, p) => sum + p.amount);

  int spentIn(DateTime month) => _expenses
      .where(
        (e) => e.spentOn.year == month.year && e.spentOn.month == month.month,
      )
      .fold(0, (sum, e) => sum + e.amount);

  int payrollIn(DateTime month) => _payslips
      .where((p) => p.month.year == month.year && p.month.month == month.month)
      .fold(0, (sum, p) => sum + p.gross);

  /// First days of the last [count] months, oldest first, ending this month.
  List<DateTime> months(int count) => [
    for (var i = count - 1; i >= 0; i--) DateTime(now.year, now.month - i),
  ];

  /// Records money received. Tells the parent when the office recorded it, and
  /// the office when a parent paid.
  Payment pay(
    String invoiceId, {
    required int amount,
    required PayMethod method,
    required String by,
  }) {
    final i = _invoices[invoiceId]!;
    final paying = amount.clamp(0, i.balance);
    final p = Payment(
      id: 'R${_lastReceipt + 1}',
      invoiceId: invoiceId,
      amount: paying,
      method: method,
      paidAt: now,
      paidBy: by,
    );
    commit(() {
      _lastReceipt++;
      _payments = [p, ..._payments];
      _invoices = {..._invoices, i.id: i.copyWith(paid: i.paid + paying)};
    });
    if (paying == i.balance) _withdrawReminder(i.id);
    if (directory.person(by).role == Role.parent) {
      inbox.notify(
        [_accountant],
        kind: AlertKind.fee,
        title: '${directory.nameOf(by)} paid',
        body: '${i.title} for ${directory.nameOf(i.studentId)}.',
        link: 'invoices:$invoiceId',
      );
    } else {
      inbox.notify(
        _family(i),
        kind: AlertKind.fee,
        title: 'Payment received',
        body: '${_nameOf(i)}. Your receipt is ready.',
        link: 'fees:$invoiceId',
        about: p.id,
      );
    }
    return p;
  }

  /// Whether the office wrote a payment down and can take it back. What a parent
  /// paid stays paid.
  bool isByOffice(Payment p) => directory.find(p.paidBy) is Staff;

  /// Takes back a payment that should not have been written down. The bill is
  /// owed as it was before, along with anything written off since.
  void undoPayment(String paymentId) {
    final p = _payments.where((p) => p.id == paymentId).firstOrNull;
    if (p == null || !isByOffice(p)) return;
    final i = _invoices[p.invoiceId]!;
    commit(() {
      _payments = _payments.where((other) => other.id != p.id).toList();
      _invoices = {
        ..._invoices,
        i.id: i.copyWith(paid: i.paid - p.amount, writtenOff: 0),
      };
    });
    inbox.notify(
      {...inbox.withdraw(p.id), ...inbox.withdraw(_writeOff(i.id))},
      kind: AlertKind.fee,
      title: 'Payment taken back',
      body: 'It was written down by mistake. ${_nameOf(i)} is still owed.',
      link: 'fees:${i.id}',
    );
  }

  /// Whether a family has already been reminded of a bill today.
  bool wasReminded(Invoice i) =>
      i.remindedAt != null && sameDay(i.remindedAt!, now);

  /// Whether a reminder would do anything: something is left to pay, somebody in
  /// the family can sign in to read it, and none has gone out today.
  bool canRemind(Invoice i) =>
      !i.isPaid && !wasReminded(i) && _family(i).isNotEmpty;

  static String _reminder(String invoiceId) => '$invoiceId/reminder';

  /// Reminds families of bills they still have to pay, once a day at most.
  void remind(Iterable<String> invoiceIds) {
    final targets = [
      for (final id in invoiceIds)
        if (_invoices[id] case final Invoice i when canRemind(i)) i,
    ];
    commit(
      () => _invoices = {
        ..._invoices,
        for (final i in targets) i.id: i.copyWith(remindedAt: () => now),
      },
    );
    for (final i in targets) {
      inbox.notify(
        _family(i),
        kind: AlertKind.fee,
        title: 'Fee reminder for ${directory.student(i.studentId).firstName}',
        body: '${i.title} is waiting to be paid.',
        link: 'fees:${i.id}',
        about: _reminder(i.id),
      );
    }
  }

  /// Takes back the reminder of a bill with nothing left to pay. One that nobody
  /// has read does not count as sent, in case the bill is owed again.
  void _withdrawReminder(String invoiceId) {
    final i = _invoices[invoiceId]!;
    final unread = inbox.unreadBy(_reminder(i.id));
    inbox.withdraw(_reminder(i.id));
    if (unread.isNotEmpty && unread.containsAll(_family(i))) {
      _put(i.copyWith(remindedAt: () => null));
    }
  }

  /// Bills every student in the given classes. Returns the bills.
  List<Invoice> issue({
    required String title,
    required List<InvoiceLine> lines,
    required List<String> classIds,
    required DateTime dueOn,
  }) {
    final batch = newId('batch');
    final fresh = [
      for (final c in classIds)
        for (final s in directory.studentsIn(c))
          Invoice(
            id: newId('inv'),
            studentId: s.id,
            title: title,
            lines: lines,
            issuedOn: clock.today,
            dueOn: dueOn,
            batch: batch,
          ),
    ];
    commit(() => _invoices = {..._invoices, for (final i in fresh) i.id: i});
    for (final i in fresh) {
      inbox.notify(
        _family(i),
        kind: AlertKind.fee,
        title: 'New invoice: $title',
        body: 'For ${directory.student(i.studentId).firstName}.',
        link: 'fees:${i.id}',
        about: i.id,
      );
    }
    return fresh;
  }

  /// The bills that went out together with one, itself included.
  List<Invoice> sentWith(Invoice bill) => [
    for (final i in _invoices.values)
      if (i.id == bill.id || (i.batch != null && i.batch == bill.batch)) i,
  ];

  /// Takes back bills nothing has been paid on, as if they had never been sent.
  /// Families who know of one hear that they do not have to pay it.
  void takeBack(Iterable<String> invoiceIds) {
    final gone = {
      for (final id in invoiceIds)
        if (_invoices[id] case final Invoice i when i.paid == 0) id: i,
    };
    if (gone.isEmpty) return;
    commit(
      () => _invoices = {
        for (final i in _invoices.values)
          if (!gone.containsKey(i.id)) i.id: i,
      },
    );
    for (final i in gone.values) {
      final unaware = inbox.unreadBy(i.id);
      inbox
        ..withdraw(i.id)
        ..withdraw(_reminder(i.id))
        ..notify(
          _family(i).difference(unaware),
          kind: AlertKind.fee,
          title: 'Bill taken back',
          body: '${_nameOf(i)} does not have to be paid any more.',
          link: 'fees:/${i.studentId}',
        );
    }
  }

  static String _writeOff(String invoiceId) => '$invoiceId/write-off';

  /// Stops asking for what is left on a bill that was paid in part.
  void writeOff(String invoiceId) {
    final i = _invoices[invoiceId]!;
    if (i.isPaid || i.paid == 0) return;
    _put(i.copyWith(writtenOff: i.balance));
    _withdrawReminder(i.id);
    inbox.notify(
      _family(i),
      kind: AlertKind.fee,
      title: 'Nothing more to pay',
      body: 'The school has written off the rest of ${_nameOf(i)}.',
      link: 'fees:${i.id}',
      about: _writeOff(i.id),
    );
  }

  /// Asks for the rest of a bill after all.
  void undoWriteOff(String invoiceId) {
    final i = _invoices[invoiceId]!;
    if (i.writtenOff == 0) return;
    _put(i.copyWith(writtenOff: 0));
    inbox.notify(
      inbox.withdraw(_writeOff(i.id)),
      kind: AlertKind.fee,
      title: 'Not written off after all',
      body: 'The rest of ${_nameOf(i)} still has to be paid.',
      link: 'fees:${i.id}',
    );
  }

  // Spending -----------------------------------------------------------------

  /// Newest first.
  List<Expense> expenses({DateTime? month}) =>
      _expenses
          .where(
            (e) =>
                month == null ||
                (e.spentOn.year == month.year &&
                    e.spentOn.month == month.month),
          )
          .toList()
        ..sort((a, b) => b.spentOn.compareTo(a.spentOn));

  /// Spending per category, largest first. Empty categories are left out.
  List<({ExpenseCategory category, int amount})> byCategory({DateTime? month}) {
    final totals = <ExpenseCategory, int>{};
    for (final e in expenses(month: month)) {
      totals[e.category] = (totals[e.category] ?? 0) + e.amount;
    }
    return [for (final t in totals.entries) (category: t.key, amount: t.value)]
      ..sort((a, b) => b.amount.compareTo(a.amount));
  }

  void addExpense({
    required String title,
    required String vendor,
    required ExpenseCategory category,
    required int amount,
    required DateTime spentOn,
    required String by,
  }) => commit(
    () => _expenses = [
      Expense(
        id: newId('exp'),
        title: title,
        vendor: vendor,
        category: category,
        amount: amount,
        spentOn: spentOn,
        recordedBy: by,
      ),
      ..._expenses,
    ],
  );

  void removeExpense(String id) =>
      commit(() => _expenses = _expenses.where((e) => e.id != id).toList());

  // Payroll ------------------------------------------------------------------

  static const _deductionRate = 0.18;

  /// Newest first.
  List<Payslip> payslipsFor(String staffId) =>
      _payslips.where((p) => p.staffId == staffId).toList()
        ..sort((a, b) => b.month.compareTo(a.month));

  /// Everyone's payslips for one month.
  List<Payslip> payslipsIn(DateTime month) => [
    for (final p in _payslips)
      if (p.month.year == month.year && p.month.month == month.month) p,
  ];

  /// What someone has been paid for a month so far, or null.
  Payslip? payslipFor(String staffId, DateTime month) =>
      payslipsIn(month).where((p) => p.staffId == staffId).firstOrNull;

  /// Staff still to be paid for a month, or for the rest of it: everyone who
  /// worked here for some of it, whether or not they have left since.
  List<Staff> unpaidStaff(DateTime month) => [
    for (final s in directory.people.whereType<Staff>())
      if (preview(s, month).gross > 0) s,
  ];

  /// How many days there are in a month.
  static int daysIn(DateTime month) =>
      DateTime(month.year, month.month + 1, 0).day;

  /// On how many days of a month someone belonged to the staff.
  static int daysHere(Staff s, DateTime month) {
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month, daysIn(month));
    final from = s.joined.isAfter(first) ? s.joined : first;
    final to = switch (s.leftOn) {
      final left? when left.isBefore(last) => left,
      _ => last,
    };
    return math.max(0, daysBetween(from, to) + 1);
  }

  /// The first month anyone was paid for here, or this one before that.
  DateTime get firstPayMonth => _payslips.fold(
    DateTime(now.year, now.month),
    (first, p) => p.month.isBefore(first) ? p.month : first,
  );

  /// Months up to this one that someone is still to be paid for, oldest first.
  /// With [staffId], only those that person is waiting for.
  List<DateTime> unpaidMonths({String? staffId}) {
    final first = firstPayMonth;
    return [
      for (var m = first; !m.isAfter(now); m = DateTime(m.year, m.month + 1))
        if (unpaidStaff(m).any((s) => staffId == null || s.id == staffId)) m,
    ];
  }

  /// What someone is still owed for a month. Whoever joined or left during it is
  /// paid for the days they were here. Someone who was paid up to the day they
  /// left, and is back after all, is owed the rest.
  Payslip preview(Staff s, DateTime month) {
    final gross = (s.monthlyPay * daysHere(s, month) / daysIn(month)).round();
    final had = payslipFor(s.id, month);
    return Payslip(
      staffId: s.id,
      month: DateTime(month.year, month.month),
      gross: gross - (had?.gross ?? 0),
      deductions: (gross * _deductionRate).round() - (had?.deductions ?? 0),
      paidAt: now,
    );
  }

  /// Pays everyone what they are still owed for [month] and returns that. Their
  /// payslip has all they were paid for the month.
  List<Payslip> runPayroll(DateTime month) {
    final fresh = [for (final s in unpaidStaff(month)) preview(s, month)];
    if (fresh.isEmpty) return fresh;
    commit(() {
      for (final p in fresh) {
        final had = payslipFor(p.staffId, month);
        _payslips = [
          for (final other in _payslips)
            if (other != had) other,
          had?.and(p) ?? p,
        ];
      }
    });
    inbox.notify(
      [
        for (final p in fresh)
          if (directory.person(p.staffId).active) p.staffId,
      ],
      kind: AlertKind.fee,
      title: 'You have been paid',
      body: 'Your payslip for ${DateFormat('MMMM').format(month)} is ready.',
      link: 'payslips',
    );
    return fresh;
  }

  @override
  String get key => 'finance';

  @override
  Json toJson() => {
    'invoices': [for (final i in _invoices.values) i.toJson()],
    'payments': [for (final p in _payments) p.toJson()],
    'lastReceipt': _lastReceipt,
    'expenses': [for (final e in _expenses) e.toJson()],
    'payslips': [for (final p in _payslips) p.toJson()],
  };

  @override
  void restore(Json json) => commit(() {
    _invoices = {
      for (final i in json.list('invoices', Invoice.fromJson)) i.id: i,
    };
    _payments = json.list('payments', Payment.fromJson);
    _lastReceipt = json.integerOr('lastReceipt') ?? _newestReceipt(_payments);
    _expenses = json.list('expenses', Expense.fromJson);
    _payslips = json.list('payslips', Payslip.fromJson);
  });
}
