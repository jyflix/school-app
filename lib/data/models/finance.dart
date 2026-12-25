import 'json.dart';

/// All amounts in this file are whole minor units (cents).
final class InvoiceLine {
  const InvoiceLine(this.label, this.amount);
  final String label;
  final int amount;

  Json toJson() => {'label': label, 'amount': amount};
  factory InvoiceLine.fromJson(Json j) =>
      InvoiceLine(j.str('label'), j.integer('amount'));
}

enum PayMethod {
  card('Card'),
  bank('Bank transfer'),
  cash('Cash'),
  wallet('School wallet');

  const PayMethod(this.label);
  final String label;
}

final class Payment {
  const Payment({
    required this.id,
    required this.invoiceId,
    required this.amount,
    required this.method,
    required this.paidAt,
    required this.paidBy,
  });

  /// Doubles as the receipt number.
  final String id;
  final String invoiceId;
  final int amount;
  final PayMethod method;
  final DateTime paidAt;
  final String paidBy;

  Json toJson() => {
    'id': id,
    'invoiceId': invoiceId,
    'amount': amount,
    'method': method.name,
    'paidAt': paidAt.toIso8601String(),
    'paidBy': paidBy,
  };

  factory Payment.fromJson(Json j) => Payment(
    id: j.str('id'),
    invoiceId: j.str('invoiceId'),
    amount: j.integer('amount'),
    method: PayMethod.values.byName(j.str('method')),
    paidAt: j.date('paidAt'),
    paidBy: j.str('paidBy'),
  );
}

enum InvoiceState { due, overdue, partial, paid }

final class Invoice {
  const Invoice({
    required this.id,
    required this.studentId,
    required this.title,
    required this.lines,
    required this.issuedOn,
    required this.dueOn,
    this.batch,
    this.paid = 0,
    this.writtenOff = 0,
    this.remindedAt,
  });

  final String id;
  final String studentId;
  final String title;
  final List<InvoiceLine> lines;
  final DateTime issuedOn;
  final DateTime dueOn;

  /// Shared by the bills that were sent out together.
  final String? batch;
  final int paid;

  /// What the school no longer asks for. Only ever all that was left once part
  /// had been paid, so nothing is paid after it.
  final int writtenOff;
  final DateTime? remindedAt;

  int get total => lines.fold(0, (sum, l) => sum + l.amount);

  /// What the family is asked for in all.
  int get asked => total - writtenOff;
  int get balance => asked - paid;

  /// Whether nothing is left to pay.
  bool get isPaid => balance <= 0;

  InvoiceState stateAt(DateTime now) => switch (this) {
    _ when isPaid => InvoiceState.paid,
    _ when daysBetween(dueOn, now) > 0 => InvoiceState.overdue,
    _ when paid > 0 => InvoiceState.partial,
    _ => InvoiceState.due,
  };

  Invoice copyWith({
    int? paid,
    int? writtenOff,
    DateTime? Function()? remindedAt,
  }) => Invoice(
    id: id,
    studentId: studentId,
    title: title,
    lines: lines,
    issuedOn: issuedOn,
    dueOn: dueOn,
    batch: batch,
    paid: paid ?? this.paid,
    writtenOff: writtenOff ?? this.writtenOff,
    remindedAt: remindedAt == null ? this.remindedAt : remindedAt(),
  );

  Json toJson() => {
    'id': id,
    'studentId': studentId,
    'title': title,
    'lines': [for (final l in lines) l.toJson()],
    'issuedOn': issuedOn.toIso8601String(),
    'dueOn': dueOn.toIso8601String(),
    'batch': batch,
    'paid': paid,
    'writtenOff': writtenOff,
    'remindedAt': remindedAt?.toIso8601String(),
  };

  factory Invoice.fromJson(Json j) => Invoice(
    id: j.str('id'),
    studentId: j.str('studentId'),
    title: j.str('title'),
    lines: j.list('lines', InvoiceLine.fromJson),
    issuedOn: j.date('issuedOn'),
    dueOn: j.date('dueOn'),
    batch: j.strOr('batch'),
    paid: j.integer('paid'),
    writtenOff: j.integerOr('writtenOff') ?? 0,
    remindedAt: j.dateOr('remindedAt'),
  );
}

enum ExpenseCategory {
  supplies('Supplies'),
  utilities('Utilities'),
  repairs('Repairs'),
  transport('Transport'),
  events('Events'),
  food('Canteen'),
  other('Other');

  const ExpenseCategory(this.label);
  final String label;
}

final class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.vendor,
    required this.category,
    required this.amount,
    required this.spentOn,
    required this.recordedBy,
  });

  final String id;
  final String title;
  final String vendor;
  final ExpenseCategory category;
  final int amount;
  final DateTime spentOn;
  final String recordedBy;

  Json toJson() => {
    'id': id,
    'title': title,
    'vendor': vendor,
    'category': category.name,
    'amount': amount,
    'spentOn': spentOn.toIso8601String(),
    'recordedBy': recordedBy,
  };

  factory Expense.fromJson(Json j) => Expense(
    id: j.str('id'),
    title: j.str('title'),
    vendor: j.str('vendor'),
    category: ExpenseCategory.values.byName(j.str('category')),
    amount: j.integer('amount'),
    spentOn: j.date('spentOn'),
    recordedBy: j.str('recordedBy'),
  );
}

/// One person's pay for one month.
final class Payslip {
  const Payslip({
    required this.staffId,
    required this.month,
    required this.gross,
    required this.deductions,
    required this.paidAt,
  });

  final String staffId;

  /// First day of the month being paid.
  final DateTime month;
  final int gross;
  final int deductions;
  final DateTime paidAt;

  int get net => gross - deductions;

  /// One payslip for the month, once the [rest] of it has been paid too.
  Payslip and(Payslip rest) => Payslip(
    staffId: staffId,
    month: month,
    gross: gross + rest.gross,
    deductions: deductions + rest.deductions,
    paidAt: rest.paidAt,
  );

  Json toJson() => {
    'staffId': staffId,
    'month': month.toIso8601String(),
    'gross': gross,
    'deductions': deductions,
    'paidAt': paidAt.toIso8601String(),
  };

  factory Payslip.fromJson(Json j) => Payslip(
    staffId: j.str('staffId'),
    month: j.date('month'),
    gross: j.integer('gross'),
    deductions: j.integer('deductions'),
    paidAt: j.date('paidAt'),
  );
}
