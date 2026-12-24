import '../../core/core.dart';
import '../../data/data.dart';

/// How a loan stands: `9 days left`, `Due today`, `2 days late`.
String loanWords(Fmt fmt, Loan loan) =>
    switch (daysBetween(fmt.now, loan.dueOn)) {
      < 0 && final d => '${Fmt.count(-d, 'day')} late',
      0 => 'Due today',
      1 => 'Due tomorrow',
      final d => '$d days left',
    };

/// Red once it is late, amber on the last day or two.
Tone loanTone(Fmt fmt, Loan loan) => switch (daysBetween(fmt.now, loan.dueOn)) {
  < 0 => Tone.bad,
  < 2 => Tone.warn,
  _ => Tone.plain,
};

/// `1st`, `2nd`, `3rd`, `11th`.
String ordinal(int n) {
  final tail = switch (n % 100) {
    11 || 12 || 13 => 'th',
    _ => switch (n % 10) {
      1 => 'st',
      2 => 'nd',
      3 => 'rd',
      _ => 'th',
    },
  };
  return '$n$tail';
}

/// A due date as the library stamps it: `31 MAR`.
String stampDate(Fmt fmt, DateTime date) =>
    fmt.shortDate(date).split(' ').take(2).join(' ').toUpperCase();

/// The number printed on someone's ID card, worked out the same way the card
/// does it.
String cardNumber(String personId) {
  var n = 7;
  for (final c in personId.codeUnits) {
    n = (n * 31 + c) % 899999;
  }
  return '${100000 + n}';
}

/// First names for students, and what everyone calls them for grown-ups.
String shortName(Person person) =>
    person is Student ? person.firstName : person.displayName;

/// `One is being kept for someone else.`, for the copies behind the desk.
String keptWords(int kept, {required Book of}) =>
    '${of.copies == 1
        ? 'It is'
        : kept == 1
        ? 'One is'
        : '$kept are'} being kept for someone else.';
