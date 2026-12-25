import '../hash.dart';
import '../models/models.dart';
import 'seed_people.dart';

DateTime _school(DateTime today, int days) {
  var d = dayOf(today);
  final step = days < 0 ? -1 : 1;
  for (var left = days.abs(); left > 0;) {
    d = addDays(d, step);
    if (isSchoolDay(d)) left--;
  }
  return d;
}

DateTime _at(DateTime day, int hour, [int minute = 0]) =>
    DateTime(day.year, day.month, day.day, hour, minute);

// Finance ---------------------------------------------------------------------

({
  List<Invoice> invoices,
  List<Payment> payments,
  List<Expense> expenses,
  List<Payslip> payslips,
})
demoFinance(DateTime now, List<Student> students, List<Staff> staff) {
  final today = dayOf(now);
  final invoices = <Invoice>[];
  final payments = <Payment>[];
  var receipt = 0;

  void bill({
    required String id,
    required Student student,
    required String title,
    required List<InvoiceLine> lines,
    required DateTime due,
    double paidShare = 1,
    DateTime? paidAt,
  }) {
    final total = lines.fold(0, (sum, l) => sum + l.amount);
    // Part payments come in round amounts.
    final paid = paidShare >= 1
        ? total
        : (total * paidShare / 5000).round() * 5000;
    invoices.add(
      Invoice(
        id: id,
        studentId: student.id,
        title: title,
        lines: lines,
        issuedOn: addDays(due, -30),
        dueOn: due,
        paid: paid,
      ),
    );
    if (paid == 0) return;
    receipt++;
    payments.add(
      Payment(
        id: 'R${100000 + receipt * 7}',
        invoiceId: id,
        amount: paid,
        method: PayMethod.values[stableHash('how/$id') % 3],
        paidAt: paidAt ?? due,
        paidBy: student.guardianIds.first,
      ),
    );
  }

  for (final s in students) {
    final upper = const {'7A', '7B', '8A', '8B'}.contains(s.classId);
    final lines = [
      InvoiceLine('Tuition', upper ? 105000 : 93000),
      const InvoiceLine('Books and materials', 12000),
      const InvoiceLine('Technology', 9000),
      InvoiceLine('Activities', upper ? 9000 : 6000),
    ];
    final isDemo = s.id == Cast.maya || s.id == Cast.leo;
    for (var part = 1; part <= 4; part++) {
      final due = part == 4
          ? _school(today, 5)
          : addDays(today, -(150 - (part - 1) * 52));
      final roll = stableUnit('pay/$part/${s.id}');
      final double share;
      DateTime? when;
      if (part < 4) {
        final struggling = !isDemo && part == 3 && roll > .93;
        share = struggling ? (roll > .965 ? 0 : .5) : 1;
        when = addDays(due, -((roll * 34).floor() - 8)).add(
          Duration(
            hours: 9 + (roll * 1000).floor() % 8,
            minutes: (roll * 6000).floor() % 60,
          ),
        );
      } else {
        share = isDemo
            ? 0
            : roll < .54
            ? 1
            : (roll < .6 ? .5 : 0);
        when = addDays(
          today,
          -(roll * 28).floor(),
        ).add(Duration(hours: 8, minutes: 5 + (roll * 9000).floor() % 120));
      }
      if (when.isAfter(now)) when = now.subtract(const Duration(minutes: 40));
      bill(
        id: 'inv-$part-${s.id}',
        student: s,
        title: 'Instalment $part of 4',
        lines: lines,
        due: due,
        paidShare: share,
        paidAt: when,
      );
    }
    if (s.routeId != null) {
      final late = !isDemo && stableUnit('bus/${s.id}') > .88;
      bill(
        id: 'inv-bus-${s.id}',
        student: s,
        title: 'Bus pass, Term 2',
        lines: const [InvoiceLine('School bus, 12 weeks', 18000)],
        due: addDays(today, -12),
        paidShare: late ? 0 : 1,
        paidAt: addDays(today, -20).add(const Duration(hours: 11)),
      );
    }
    if (s.classId == '8A' || s.classId == '8B') {
      bill(
        id: 'inv-trip-${s.id}',
        student: s,
        title: 'Museum trip',
        lines: const [
          InvoiceLine('Entry and planetarium', 2200),
          InvoiceLine('Coach', 1300),
        ],
        due: _school(today, 3),
        paidShare: !isDemo && stableUnit('trip/${s.id}') < .6 ? 1 : 0,
        paidAt: _at(_school(today, -1), 18, 12),
      );
    }
  }

  DateTime month(int back, int day) =>
      DateTime(today.year, today.month - back, day);
  var serial = 0;
  Expense spend(
    int back,
    int day,
    String title,
    String vendor,
    ExpenseCategory c,
    int amount,
  ) {
    serial++;
    final date = month(back, day);
    return Expense(
      id: 'exp-$serial',
      title: title,
      vendor: vendor,
      category: c,
      amount: amount * 100,
      // This month's list never runs ahead of the calendar.
      spentOn: date.isAfter(today) ? today : date,
      recordedBy: Cast.bell,
    );
  }

  const u = ExpenseCategory.utilities;
  const f = ExpenseCategory.food;
  const t = ExpenseCategory.transport;
  final expenses = [
    for (var back = 0; back < 6; back++) ...[
      spend(
        back,
        3,
        'Electricity',
        'City Power',
        u,
        1840 + stableHash('e$back') % 420,
      ),
      spend(
        back,
        5,
        'Canteen produce',
        'Green Basket',
        f,
        2650 + stableHash('f$back') % 700,
      ),
      spend(
        back,
        8,
        'Diesel, three buses',
        'Harbour Fuels',
        t,
        1420 + stableHash('d$back') % 380,
      ),
    ],
    spend(0, 2, 'Magenta toner', 'Paper & Ink', ExpenseCategory.supplies, 86),
    spend(0, 4, 'Goggles for Lab 2', 'LabWorks', ExpenseCategory.supplies, 312),
    spend(0, 6, 'Side gate hinge', 'Fixwell', ExpenseCategory.repairs, 140),
    spend(1, 12, 'Football nets', 'Play On', ExpenseCategory.events, 265),
    spend(1, 15, 'Projector bulbs', 'BrightCo', ExpenseCategory.supplies, 420),
    spend(1, 21, 'Brake service, East line', 'Harbour Garage', t, 980),
    spend(2, 11, 'Stage lights hire', 'Limelight', ExpenseCategory.events, 740),
    spend(
      2,
      18,
      'Roof repair, sports hall',
      'Topside',
      ExpenseCategory.repairs,
      3150,
    ),
    spend(
      3,
      9,
      'Library shelving',
      'Oak & Pine',
      ExpenseCategory.supplies,
      1260,
    ),
    spend(3, 23, 'Water fountains', 'ClearFlow', ExpenseCategory.repairs, 2890),
    spend(4, 14, 'Sports day prizes', 'Play On', ExpenseCategory.events, 330),
    spend(
      5,
      20,
      'Paint for corridors',
      'Topside',
      ExpenseCategory.repairs,
      610,
    ),
  ];

  final payslips = [
    for (var back = 1; back <= 5; back++)
      for (final s in staff)
        Payslip(
          staffId: s.id,
          month: month(back, 1),
          gross: s.monthlyPay,
          deductions: (s.monthlyPay * .18).round(),
          paidAt: month(back, 27).add(const Duration(hours: 10)),
        ),
  ];
  return (
    invoices: invoices,
    payments: payments,
    expenses: expenses,
    payslips: payslips,
  );
}

// Library ---------------------------------------------------------------------

const demoBooks = <Book>[
  Book(
    id: 'bk-secret',
    title: 'The Secret Garden',
    author: 'Frances Hodgson Burnett',
    genre: Genre.classic,
    year: 1911,
    pages: 331,
    shelf: 'C2',
    copies: 4,
    blurb: 'A lonely girl, a locked gate and a garden that needs someone to believe in it.',
  ),
  Book(
    id: 'bk-treasure',
    title: 'Treasure Island',
    author: 'Robert Louis Stevenson',
    genre: Genre.adventure,
    year: 1883,
    pages: 292,
    shelf: 'A1',
    copies: 3,
    blurb:
        'A map, a mutiny and the most charming pirate you should never trust.',
  ),
  Book(
    id: 'bk-alice',
    title: 'Alice\u2019s Adventures in Wonderland',
    author: 'Lewis Carroll',
    genre: Genre.fantasy,
    year: 1865,
    pages: 192,
    shelf: 'F1',
    copies: 3,
    blurb: 'Down the hole, past logic and out the other side.',
  ),
  Book(
    id: 'bk-oz',
    title: 'The Wonderful Wizard of Oz',
    author: 'L. Frank Baum',
    genre: Genre.fantasy,
    year: 1900,
    pages: 259,
    shelf: 'F1',
    copies: 2,
    blurb: 'Four friends go looking for things they already have.',
  ),
  Book(
    id: 'bk-eighty',
    title: 'Around the World in Eighty Days',
    author: 'Jules Verne',
    genre: Genre.adventure,
    year: 1872,
    pages: 252,
    shelf: 'A2',
    copies: 2,
    blurb: 'One bet, one very punctual man and every kind of transport.',
  ),
  Book(
    id: 'bk-leagues',
    title: 'Twenty Thousand Leagues Under the Seas',
    author: 'Jules Verne',
    genre: Genre.adventure,
    year: 1870,
    pages: 426,
    shelf: 'A2',
    copies: 2,
    blurb: 'A submarine, a captain with a grudge and the whole deep ocean.',
  ),
  Book(
    id: 'bk-journey',
    title: 'Journey to the Centre of the Earth',
    author: 'Jules Verne',
    genre: Genre.adventure,
    year: 1864,
    pages: 240,
    shelf: 'A2',
    copies: 2,
    blurb: 'Start at a volcano in Iceland and keep going down.',
  ),
  Book(
    id: 'bk-time',
    title: 'The Time Machine',
    author: 'H. G. Wells',
    genre: Genre.science,
    year: 1895,
    pages: 118,
    shelf: 'S1',
    copies: 2,
    blurb: 'The first great trip to the future, and it is not what he hoped.',
  ),
  Book(
    id: 'bk-worlds',
    title: 'The War of the Worlds',
    author: 'H. G. Wells',
    genre: Genre.science,
    year: 1898,
    pages: 192,
    shelf: 'S1',
    copies: 2,
    blurb: 'Martians land in Surrey and nobody is ready.',
  ),
  Book(
    id: 'bk-holmes',
    title: 'The Adventures of Sherlock Holmes',
    author: 'Arthur Conan Doyle',
    genre: Genre.mystery,
    year: 1892,
    pages: 307,
    shelf: 'M1',
    copies: 3,
    blurb: 'Twelve cases, one violin and a great deal of tobacco ash.',
  ),
  Book(
    id: 'bk-hound',
    title: 'The Hound of the Baskervilles',
    author: 'Arthur Conan Doyle',
    genre: Genre.mystery,
    year: 1902,
    pages: 256,
    shelf: 'M1',
    copies: 1,
    blurb: 'Something enormous is out on the moor.',
  ),
  Book(
    id: 'bk-moonstone',
    title: 'The Moonstone',
    author: 'Wilkie Collins',
    genre: Genre.mystery,
    year: 1868,
    pages: 482,
    shelf: 'M2',
    copies: 1,
    blurb: 'A stolen diamond, and everyone who tells the story is hiding something.',
  ),
  Book(
    id: 'bk-women',
    title: 'Little Women',
    author: 'Louisa May Alcott',
    genre: Genre.classic,
    year: 1868,
    pages: 449,
    shelf: 'C1',
    copies: 3,
    blurb: 'Four sisters, four very different ideas of a good life.',
  ),
  Book(
    id: 'bk-anne',
    title: 'Anne of Green Gables',
    author: 'L. M. Montgomery',
    genre: Genre.classic,
    year: 1908,
    pages: 320,
    shelf: 'C2',
    copies: 2,
    blurb: 'They sent for a boy. They got Anne, and never looked back.',
  ),
  Book(
    id: 'bk-wild',
    title: 'The Call of the Wild',
    author: 'Jack London',
    genre: Genre.adventure,
    year: 1903,
    pages: 172,
    shelf: 'A1',
    copies: 2,
    blurb: 'A house dog learns what he really is in the frozen north.',
  ),
  Book(
    id: 'bk-fang',
    title: 'White Fang',
    author: 'Jack London',
    genre: Genre.adventure,
    year: 1906,
    pages: 298,
    shelf: 'A1',
    copies: 2,
    blurb: 'The other direction: from wolf to friend.',
  ),
  Book(
    id: 'bk-jungle',
    title: 'The Jungle Book',
    author: 'Rudyard Kipling',
    genre: Genre.adventure,
    year: 1894,
    pages: 277,
    shelf: 'A1',
    copies: 2,
    blurb: 'Stories of Mowgli, a mongoose and the law of the pack.',
  ),
  Book(
    id: 'bk-peter',
    title: 'Peter and Wendy',
    author: 'J. M. Barrie',
    genre: Genre.fantasy,
    year: 1911,
    pages: 267,
    shelf: 'F2',
    copies: 2,
    blurb: 'Second star to the right, and mind the crocodile.',
  ),
  Book(
    id: 'bk-princess',
    title: 'A Little Princess',
    author: 'Frances Hodgson Burnett',
    genre: Genre.classic,
    year: 1905,
    pages: 266,
    shelf: 'C2',
    copies: 2,
    blurb: 'What is left when everything you own is taken away?',
  ),
  Book(
    id: 'bk-beauty',
    title: 'Black Beauty',
    author: 'Anna Sewell',
    genre: Genre.classic,
    year: 1877,
    pages: 255,
    shelf: 'C3',
    copies: 2,
    blurb: 'A horse tells his own life story, kind masters and cruel ones.',
  ),
  Book(
    id: 'bk-willows',
    title: 'The Wind in the Willows',
    author: 'Kenneth Grahame',
    genre: Genre.fantasy,
    year: 1908,
    pages: 302,
    shelf: 'F2',
    copies: 2,
    blurb: 'Mole, Rat, Badger and one toad who should not be allowed to drive.',
  ),
  Book(
    id: 'bk-frank',
    title: 'Frankenstein',
    author: 'Mary Shelley',
    genre: Genre.science,
    year: 1818,
    pages: 280,
    shelf: 'S1',
    copies: 2,
    blurb: 'Written at eighteen, on a dare. Who is the monster?',
  ),
  Book(
    id: 'bk-carol',
    title: 'A Christmas Carol',
    author: 'Charles Dickens',
    genre: Genre.classic,
    year: 1843,
    pages: 104,
    shelf: 'C1',
    copies: 12,
    blurb: 'One night, three ghosts and a last chance.',
  ),
  Book(
    id: 'bk-gulliver',
    title: 'Gulliver\u2019s Travels',
    author: 'Jonathan Swift',
    genre: Genre.adventure,
    year: 1726,
    pages: 306,
    shelf: 'A3',
    copies: 1,
    blurb: 'Too big, then too small, then very confused by horses.',
  ),
  Book(
    id: 'bk-crusoe',
    title: 'Robinson Crusoe',
    author: 'Daniel Defoe',
    genre: Genre.adventure,
    year: 1719,
    pages: 320,
    shelf: 'A3',
    copies: 1,
    blurb: 'Alone on an island, with a long list of things to make.',
  ),
  Book(
    id: 'bk-sawyer',
    title: 'The Adventures of Tom Sawyer',
    author: 'Mark Twain',
    genre: Genre.adventure,
    year: 1876,
    pages: 274,
    shelf: 'A3',
    copies: 2,
    blurb: 'How to get your friends to paint a fence and thank you for it.',
  ),
  Book(
    id: 'bk-pauper',
    title: 'The Prince and the Pauper',
    author: 'Mark Twain',
    genre: Genre.history,
    year: 1881,
    pages: 240,
    shelf: 'H1',
    copies: 1,
    blurb: 'Two boys swap clothes and lose their lives as they knew them.',
  ),
  Book(
    id: 'bk-origin',
    title: 'On the Origin of Species',
    author: 'Charles Darwin',
    genre: Genre.science,
    year: 1859,
    pages: 502,
    shelf: 'S2',
    copies: 1,
    blurb: 'The argument that changed how we see every living thing.',
  ),
  Book(
    id: 'bk-beagle',
    title: 'The Voyage of the Beagle',
    author: 'Charles Darwin',
    genre: Genre.science,
    year: 1839,
    pages: 432,
    shelf: 'S2',
    copies: 1,
    blurb: 'Five years at sea, collecting questions.',
  ),
  Book(
    id: 'bk-candle',
    title: 'The Chemical History of a Candle',
    author: 'Michael Faraday',
    genre: Genre.science,
    year: 1861,
    pages: 160,
    shelf: 'S2',
    copies: 2,
    blurb: 'Six lectures that find all of chemistry in one small flame.',
  ),
  Book(
    id: 'bk-mankind',
    title: 'The Story of Mankind',
    author: 'Hendrik Willem van Loon',
    genre: Genre.history,
    year: 1921,
    pages: 489,
    shelf: 'H1',
    copies: 2,
    blurb: 'All of it, told like a grandfather with excellent drawings.',
  ),
  Book(
    id: 'bk-keller',
    title: 'The Story of My Life',
    author: 'Helen Keller',
    genre: Genre.biography,
    year: 1903,
    pages: 240,
    shelf: 'B1',
    copies: 2,
    blurb: 'Learning language, one hand at a time.',
  ),
  Book(
    id: 'bk-douglass',
    title: 'Narrative of the Life of Frederick Douglass',
    author: 'Frederick Douglass',
    genre: Genre.biography,
    year: 1845,
    pages: 125,
    shelf: 'B1',
    copies: 2,
    blurb: 'He taught himself to read, then used it to break a system.',
  ),
  Book(
    id: 'bk-slavery',
    title: 'Up from Slavery',
    author: 'Booker T. Washington',
    genre: Genre.biography,
    year: 1901,
    pages: 330,
    shelf: 'B1',
    copies: 1,
    blurb: 'Building a school, brick by brick, starting with the bricks.',
  ),
  Book(
    id: 'bk-gitanjali',
    title: 'Gitanjali',
    author: 'Rabindranath Tagore',
    genre: Genre.poetry,
    year: 1912,
    pages: 104,
    shelf: 'P1',
    copies: 2,
    blurb: 'Song offerings that won Asia its first Nobel Prize.',
  ),
  Book(
    id: 'bk-verses',
    title: 'A Child\u2019s Garden of Verses',
    author: 'Robert Louis Stevenson',
    genre: Genre.poetry,
    year: 1885,
    pages: 101,
    shelf: 'P1',
    copies: 2,
    blurb: 'Shadows, swings and going to bed by day.',
  ),
  Book(
    id: 'bk-blake',
    title: 'Songs of Innocence and of Experience',
    author: 'William Blake',
    genre: Genre.poetry,
    year: 1794,
    pages: 108,
    shelf: 'P1',
    copies: 1,
    blurb: 'A lamb on one page, a tiger on another.',
  ),
];

({List<Loan> loans, List<Reservation> reservations}) demoLoans(
  DateTime now,
  List<Student> students,
) {
  final today = dayOf(now);
  var serial = 0;
  Loan loan(
    String book,
    String person,
    int issuedAgo, {
    int? returnedAgo,
    int dueIn = 14,
  }) {
    serial++;
    final issued = addDays(
      today,
      -issuedAgo,
    ).add(const Duration(hours: 12, minutes: 5));
    return Loan(
      id: 'loan-$serial',
      bookId: book,
      personId: person,
      issuedOn: issued,
      dueOn: addDays(dayOf(issued), dueIn),
      returnedOn: returnedAgo == null
          ? null
          : addDays(
              today,
              -returnedAgo,
            ).add(const Duration(hours: 12, minutes: 20)),
    );
  }

  final loans = <Loan>[
    loan('bk-secret', Cast.maya, 13),
    loan('bk-candle', Cast.maya, 5),
    loan('bk-holmes', Cast.maya, 47, returnedAgo: 36),
    loan('bk-time', Cast.maya, 80, returnedAgo: 70),
    loan('bk-treasure', Cast.leo, 16),
    loan('bk-willows', Cast.leo, 40, returnedAgo: 29),
  ];
  final out = <String, int>{'bk-secret': 1, 'bk-candle': 1, 'bk-treasure': 1};
  final pool = [
    for (final s in students)
      if (s.id != Cast.maya && s.id != Cast.leo) s,
  ];
  for (var i = 0; i < 74; i++) {
    final book = demoBooks[stableHash('book/$i') % demoBooks.length];
    final person = pool[stableHash('reader/$i') % pool.length].id;
    if (i < 30) {
      // Out right now, and never more than the library owns.
      if ((out[book.id] ?? 0) >= book.copies) continue;
      out[book.id] = (out[book.id] ?? 0) + 1;
      final ago = i < 4 ? 17 + i * 3 : stableHash('ago/$i') % 13;
      loans.add(loan(book.id, person, ago));
    } else {
      final ago = 20 + stableHash('past/$i') % 100;
      loans.add(
        loan(
          book.id,
          person,
          ago,
          returnedAgo: ago - 4 - stableHash('kept/$i') % 11,
        ),
      );
    }
  }
  // The only copy of the Hound is out, and Maya is waiting for it.
  loans
    ..removeWhere((l) => l.bookId == 'bk-hound' && l.isOut)
    ..add(loan('bk-hound', pool[31].id, 11));
  return (
    loans: loans,
    reservations: [
      Reservation(
        id: 'res-1',
        bookId: 'bk-hound',
        personId: Cast.maya,
        at: _at(_school(today, -2), 12, 30),
      ),
      Reservation(
        id: 'res-2',
        bookId: 'bk-hound',
        personId: pool[52].id,
        at: _at(_school(today, -1), 12, 10),
      ),
      Reservation(
        id: 'res-3',
        bookId: 'bk-peter',
        personId: pool[18].id,
        at: _at(_school(today, -1), 9, 52),
        ready: true,
      ),
      Reservation(
        id: 'res-4',
        bookId: 'bk-keller',
        personId: pool[77].id,
        at: _at(_school(today, -3), 12, 2),
        ready: true,
      ),
    ],
  );
}

// Transport -------------------------------------------------------------------

const demoRoutes = <BusRoute>[
  BusRoute(
    id: 'north',
    name: 'North loop',
    plate: 'LRK 204',
    driverId: Cast.nowak,
    capacity: 32,
    stops: [
      BusStop(
        id: 'n1',
        name: 'Mill Lane',
        x: .13,
        y: .2,
        morning: 7 * 60 + 2,
        afternoon: 15 * 60 + 38,
      ),
      BusStop(
        id: 'n2',
        name: 'Orchard Road',
        x: .34,
        y: .1,
        morning: 7 * 60 + 10,
        afternoon: 15 * 60 + 30,
      ),
      BusStop(
        id: 'n3',
        name: 'Station Square',
        x: .6,
        y: .17,
        morning: 7 * 60 + 18,
        afternoon: 15 * 60 + 21,
      ),
      BusStop(
        id: 'n4',
        name: 'Lakeside',
        x: .82,
        y: .3,
        morning: 7 * 60 + 27,
        afternoon: 15 * 60 + 12,
      ),
      BusStop(
        id: 'n5',
        name: 'Cedar Park',
        x: .73,
        y: .52,
        morning: 7 * 60 + 35,
        afternoon: 15 * 60 + 3,
      ),
      BusStop(
        id: 'school',
        name: 'Larkfield School',
        x: .47,
        y: .68,
        morning: 7 * 60 + 46,
        afternoon: 14 * 60 + 52,
      ),
    ],
  ),
  BusRoute(
    id: 'east',
    name: 'East line',
    plate: 'LRK 118',
    driverId: Cast.siddiqui,
    capacity: 28,
    stops: [
      BusStop(
        id: 'e1',
        name: 'Quarry Hill',
        x: .92,
        y: .86,
        morning: 7 * 60 + 8,
        afternoon: 15 * 60 + 32,
      ),
      BusStop(
        id: 'e2',
        name: 'Bridge Street',
        x: .88,
        y: .66,
        morning: 7 * 60 + 18,
        afternoon: 15 * 60 + 22,
      ),
      BusStop(
        id: 'e3',
        name: 'Market Cross',
        x: .7,
        y: .78,
        morning: 7 * 60 + 28,
        afternoon: 15 * 60 + 11,
      ),
      BusStop(
        id: 'e4',
        name: 'Fern Close',
        x: .6,
        y: .9,
        morning: 7 * 60 + 36,
        afternoon: 15 * 60 + 2,
      ),
      BusStop(
        id: 'school',
        name: 'Larkfield School',
        x: .47,
        y: .68,
        morning: 7 * 60 + 48,
        afternoon: 14 * 60 + 52,
      ),
    ],
  ),
  BusRoute(
    id: 'harbour',
    name: 'Harbour line',
    plate: 'LRK 331',
    driverId: Cast.clarke,
    capacity: 32,
    stops: [
      BusStop(
        id: 'h1',
        name: 'Pier Road',
        x: .08,
        y: .92,
        morning: 7 * 60,
        afternoon: 15 * 60 + 40,
      ),
      BusStop(
        id: 'h2',
        name: 'Boat Yard',
        x: .22,
        y: .84,
        morning: 7 * 60 + 9,
        afternoon: 15 * 60 + 31,
      ),
      BusStop(
        id: 'h3',
        name: 'Lighthouse View',
        x: .1,
        y: .66,
        morning: 7 * 60 + 18,
        afternoon: 15 * 60 + 22,
      ),
      BusStop(
        id: 'h4',
        name: 'Salt Street',
        x: .2,
        y: .48,
        morning: 7 * 60 + 27,
        afternoon: 15 * 60 + 13,
      ),
      BusStop(
        id: 'h5',
        name: 'Hill Top',
        x: .33,
        y: .56,
        morning: 7 * 60 + 36,
        afternoon: 15 * 60 + 3,
      ),
      BusStop(
        id: 'school',
        name: 'Larkfield School',
        x: .47,
        y: .68,
        morning: 7 * 60 + 47,
        afternoon: 14 * 60 + 52,
      ),
    ],
  ),
];

({List<Trip> trips, List<VehicleCheck> checks}) demoTransport(
  DateTime now,
  List<Student> students,
) {
  final today = dayOf(now);
  final arrivedAlready =
      now.hour * 60 + now.minute >= 7 * 60 + 50 && isSchoolDay(now);
  final trips = [
    if (arrivedAlready)
      for (final (i, r) in demoRoutes.indexed)
        Trip(
          routeId: r.id,
          date: today,
          run: TripRun.morning,
          state: TripState.finished,
          stopIndex: r.stops.length - 1,
          departedAt: _at(today, 7, 36),
          finishedAt: _at(today, 7, 47 + i),
          boarded: {
            for (final s in students)
              if (s.routeId == r.id && stableUnit('ride/${s.id}') < .92) s.id,
          }..addAll(r.id == 'north' ? const {Cast.maya, Cast.leo} : const {}),
          dropped: {
            for (final s in students)
              if (s.routeId == r.id && stableUnit('ride/${s.id}') < .92) s.id,
          }..addAll(r.id == 'north' ? const {Cast.maya, Cast.leo} : const {}),
        ),
  ];
  const items = [
    'Tyres and wheels',
    'Lights and indicators',
    'Brakes',
    'Mirrors and windows',
    'Doors and emergency exit',
    'Seat belts',
    'First-aid kit',
    'Fire extinguisher',
  ];
  VehicleCheck check(
    String route,
    int daysAgo,
    int fuel,
    int km, {
    String? failed,
    String note = '',
  }) => VehicleCheck(
    routeId: route,
    date: _at(_school(today, -daysAgo), 6, 40),
    passed: {for (final i in items) i: i != failed},
    fuelPercent: fuel,
    odometer: km,
    note: note,
  );
  return (
    trips: trips,
    checks: [
      check('north', 1, 64, 84212),
      check('north', 2, 78, 84158),
      check(
        'north',
        3,
        91,
        84104,
        failed: 'Lights and indicators',
        note: 'Left indicator slow. Bulb changed at noon.',
      ),
      check('north', 4, 38, 84050),
      check('north', 5, 52, 83996),
      check('east', 1, 71, 61340),
      check('harbour', 1, 45, 102884),
    ],
  );
}

// Canteen ---------------------------------------------------------------------

const demoDishes = <Dish>[
  Dish(
    id: 'd-pasta',
    name: 'Tomato basil pasta',
    kind: DishKind.main,
    price: 420,
    contains: ['Gluten'],
    vegetarian: true,
  ),
  Dish(
    id: 'd-chicken',
    name: 'Lemon chicken and rice',
    kind: DishKind.main,
    price: 480,
  ),
  Dish(
    id: 'd-satay',
    name: 'Satay noodles',
    kind: DishKind.main,
    price: 460,
    contains: ['Peanuts', 'Gluten'],
    vegetarian: true,
  ),
  Dish(
    id: 'd-dal',
    name: 'Yellow dal and flatbread',
    kind: DishKind.main,
    price: 400,
    contains: ['Gluten'],
    vegetarian: true,
  ),
  Dish(
    id: 'd-taco',
    name: 'Black bean tacos',
    kind: DishKind.main,
    price: 440,
    vegetarian: true,
  ),
  Dish(
    id: 'd-fish',
    name: 'Baked fish and potatoes',
    kind: DishKind.main,
    price: 500,
    contains: ['Fish'],
  ),
  Dish(
    id: 'd-pizza',
    name: 'Margherita slice',
    kind: DishKind.main,
    price: 380,
    contains: ['Gluten', 'Dairy'],
    vegetarian: true,
  ),
  Dish(
    id: 'd-soup',
    name: 'Vegetable soup',
    kind: DishKind.side,
    price: 220,
    vegetarian: true,
  ),
  Dish(
    id: 'd-salad',
    name: 'Crunchy salad',
    kind: DishKind.side,
    price: 180,
    vegetarian: true,
  ),
  Dish(
    id: 'd-corn',
    name: 'Corn on the cob',
    kind: DishKind.side,
    price: 150,
    contains: ['Dairy'],
    vegetarian: true,
  ),
  Dish(
    id: 'd-water',
    name: 'Water',
    kind: DishKind.drink,
    price: 60,
    vegetarian: true,
  ),
  Dish(
    id: 'd-juice',
    name: 'Orange juice',
    kind: DishKind.drink,
    price: 120,
    vegetarian: true,
  ),
  Dish(
    id: 'd-milk',
    name: 'Milk',
    kind: DishKind.drink,
    price: 90,
    contains: ['Dairy'],
    vegetarian: true,
  ),
  Dish(
    id: 'd-fruit',
    name: 'Fruit cup',
    kind: DishKind.treat,
    price: 160,
    vegetarian: true,
  ),
  Dish(
    id: 'd-yogurt',
    name: 'Yogurt and honey',
    kind: DishKind.treat,
    price: 170,
    contains: ['Dairy'],
    vegetarian: true,
  ),
  Dish(
    id: 'd-brownie',
    name: 'Oat brownie',
    kind: DishKind.treat,
    price: 190,
    contains: ['Gluten', 'Eggs'],
    vegetarian: true,
  ),
];

const demoMenu = <int, List<String>>{
  1: ['d-pasta', 'd-chicken', 'd-salad', 'd-water', 'd-juice', 'd-fruit'],
  2: ['d-satay', 'd-fish', 'd-soup', 'd-water', 'd-milk', 'd-yogurt'],
  3: ['d-dal', 'd-pizza', 'd-salad', 'd-water', 'd-juice', 'd-brownie'],
  4: ['d-taco', 'd-chicken', 'd-corn', 'd-water', 'd-juice', 'd-fruit'],
  5: ['d-fish', 'd-pizza', 'd-soup', 'd-water', 'd-milk', 'd-brownie'],
};

({List<MealOrder> orders, List<WalletEntry> wallet}) demoCanteen(
  DateTime now,
  List<Student> students,
) {
  final today = dayOf(now);
  final serving = isSchoolDay(today) ? today : nextSchoolDay(today);
  final orders = <MealOrder>[];
  final wallet = <WalletEntry>[
    WalletEntry(
      studentId: Cast.maya,
      label: 'Top-up from Anita Fernandes',
      amount: 4000,
      at: _at(_school(today, -7), 19, 4),
    ),
    WalletEntry(
      studentId: Cast.maya,
      label: 'Lunch order',
      amount: -640,
      at: _at(_school(today, -5), 7, 58),
    ),
    WalletEntry(
      studentId: Cast.maya,
      label: 'Lunch order',
      amount: -700,
      at: _at(_school(today, -3), 7, 41),
    ),
    WalletEntry(
      studentId: Cast.maya,
      label: 'Lunch order',
      amount: -540,
      at: _at(_school(today, -1), 8, 2),
    ),
    WalletEntry(
      studentId: Cast.leo,
      label: 'Top-up from Anita Fernandes',
      amount: 2500,
      at: _at(_school(today, -9), 20, 15),
    ),
    WalletEntry(
      studentId: Cast.leo,
      label: 'Lunch order',
      amount: -600,
      at: _at(_school(today, -6), 7, 50),
    ),
    WalletEntry(
      studentId: Cast.leo,
      label: 'Lunch order',
      amount: -640,
      at: _at(_school(today, -4), 7, 52),
    ),
    WalletEntry(
      studentId: Cast.leo,
      label: 'Lunch order',
      amount: -720,
      at: _at(_school(today, -2), 7, 49),
    ),
  ];
  final menu = demoMenu[serving.weekday]!;
  int price(String id) => demoDishes.firstWhere((d) => d.id == id).price;
  for (final s in students) {
    if (s.id == Cast.maya || s.id == Cast.leo) continue;
    final pick = stableHash('meal/${s.id}');
    wallet.add(
      WalletEntry(
        studentId: s.id,
        label: 'Balance brought forward',
        amount: 800 + pick % 4200,
        at: _at(_school(today, -10), 9),
      ),
    );
    if (pick % 100 > 58) continue;
    final dishes = [
      for (final id in [menu[pick % 2], menu[3 + pick % 2]])
        if (demoDishes
            .firstWhere((d) => d.id == id)
            .contains
            .every((c) => !s.allergies.contains(c)))
          id,
    ];
    if (dishes.isEmpty) continue;
    orders.add(
      MealOrder(
        id: 'meal-${s.id}',
        studentId: s.id,
        date: serving,
        dishIds: dishes,
        total: dishes.fold(0, (sum, id) => sum + price(id)),
      ),
    );
  }
  return (orders: orders, wallet: wallet);
}

// Front desk ------------------------------------------------------------------

({
  List<Visitor> visitors,
  List<GatePass> passes,
  List<LateArrival> lates,
  List<HealthVisit> visits,
  List<Ticket> tickets,
})
demoFrontDesk(DateTime now, List<Student> students) {
  final today = isSchoolDay(now) ? dayOf(now) : _school(now, -1);
  final yesterday = _school(today, -1);
  Student pick(String classId, int i) => students
      .where(
        (s) => s.classId == classId && s.id != Cast.maya && s.id != Cast.leo,
      )
      .elementAt(i);
  DateTime earlier(int hour, int minute) {
    final t = _at(today, hour, minute);
    return t.isAfter(now) ? now.subtract(const Duration(minutes: 5)) : t;
  }

  final collected = pick('6B', 3);
  final waiting = pick('7A', 5);
  return (
    visitors: [
      Visitor(
        id: 'vis-1',
        name: 'Ola Bergstrom',
        phone: '+1 303 555 0117',
        purpose: 'Museum trip planning',
        hostId: Cast.whitlock,
        badge: 2,
        arrivedAt: earlier(10, 2),
      ),
      Visitor(
        id: 'vis-2',
        name: 'Sam Achebe',
        phone: '+1 303 555 0171',
        purpose: 'Projector repair',
        hostId: Cast.zhang,
        badge: 1,
        arrivedAt: earlier(9, 31),
      ),
      Visitor(
        id: 'vis-3',
        name: 'Greta Ruiz',
        phone: '+1 303 555 0126',
        purpose: 'Admissions tour',
        hostId: Cast.cho,
        badge: 3,
        arrivedAt: earlier(8, 45),
        leftAt: earlier(9, 40),
      ),
      Visitor(
        id: 'vis-4',
        name: 'Green Basket',
        phone: '+1 303 555 0180',
        purpose: 'Canteen delivery',
        hostId: Cast.mbeki,
        badge: 1,
        arrivedAt: earlier(7, 40),
        leftAt: earlier(7, 58),
      ),
      Visitor(
        id: 'vis-5',
        name: 'Noor Al-Sayed',
        phone: '+1 303 555 0159',
        purpose: 'Meeting about reading support',
        hostId: Cast.haddad,
        badge: 1,
        arrivedAt: _at(yesterday, 13, 15),
        leftAt: _at(yesterday, 13, 50),
      ),
      Visitor(
        id: 'vis-6',
        name: 'Piotr Lis',
        phone: '+1 303 555 0133',
        purpose: 'Fire alarm check',
        hostId: Cast.mbeki,
        badge: 2,
        arrivedAt: _at(yesterday, 9, 5),
        leftAt: _at(yesterday, 11, 20),
      ),
    ],
    passes: [
      GatePass(
        id: 'pass-1',
        code: '482915',
        studentId: waiting.id,
        createdBy: waiting.guardianIds.first,
        pickupBy: 'Joan ${waiting.lastName}',
        relation: 'Aunt',
        pickupAt: _at(today, 11, 30),
        reason: 'Dentist at noon.',
      ),
      GatePass(
        id: 'pass-2',
        code: '730264',
        studentId: collected.id,
        createdBy: collected.guardianIds.first,
        pickupBy: 'Paul ${collected.lastName}',
        relation: 'Grandfather',
        pickupAt: _at(yesterday, 13),
        reason: 'Family visit.',
        state: PassState.used,
        usedAt: _at(yesterday, 13, 6),
      ),
    ],
    lates: [
      LateArrival(
        id: 'late-1',
        studentId: pick('7B', 2).id,
        at: earlier(8, 31),
        reason: 'Missed the bus',
      ),
      LateArrival(
        id: 'late-2',
        studentId: pick('6A', 7).id,
        at: earlier(8, 44),
        reason: 'Traffic',
      ),
      LateArrival(
        id: 'late-3',
        studentId: pick('5B', 4).id,
        at: earlier(9, 2),
        reason: 'Appointment',
      ),
    ],
    visits: [
      HealthVisit(
        id: 'hv-1',
        studentId: pick('6B', 8).id,
        at: earlier(9, 58),
        complaint: 'Scraped knee at break',
        care: 'Cleaned and covered.',
        outcome: CareOutcome.backToClass,
      ),
      HealthVisit(
        id: 'hv-2',
        studentId: pick('5A', 9).id,
        at: earlier(9, 25),
        complaint: 'Stomach ache',
        care: 'Lying down with water.',
        outcome: CareOutcome.resting,
      ),
      HealthVisit(
        id: 'hv-3',
        studentId: pick('8A', 6).id,
        at: _at(yesterday, 12, 50),
        complaint: 'Headache',
        care: 'Rested for 20 minutes.',
        outcome: CareOutcome.backToClass,
      ),
      HealthVisit(
        id: 'hv-4',
        studentId: Cast.leo,
        at: _at(_school(today, -9), 10, 5),
        complaint: 'Bumped elbow in PE',
        care: 'Cold pack for ten minutes.',
        outcome: CareOutcome.backToClass,
      ),
      HealthVisit(
        id: 'hv-5',
        studentId: Cast.maya,
        at: _at(_school(today, -16), 11, 15),
        complaint: 'Felt dizzy',
        care: 'Water and a snack. Temperature normal.',
        outcome: CareOutcome.backToClass,
      ),
    ],
    tickets: [
      Ticket(
        id: 'tic-1',
        title: 'Lab 2 tap will not stop dripping',
        details: 'Second sink from the window. A bucket is under it for now.',
        area: TicketArea.building,
        raisedBy: Cast.okafor,
        raisedAt: _at(yesterday, 14, 5),
      ),
      Ticket(
        id: 'tic-2',
        title: 'Library computer 3 is very slow',
        details: 'It takes five minutes to start. Students give up.',
        area: TicketArea.technology,
        raisedBy: Cast.duarte,
        raisedAt: _at(_school(today, -3), 10, 40),
        status: TicketStatus.working,
        replies: [
          TicketReply(
            authorId: Cast.cho,
            text: 'Mr Zhang will look at it during lesson 5.',
            at: _at(_school(today, -2), 9, 15),
          ),
        ],
      ),
      Ticket(
        id: 'tic-3',
        title: 'Crossing patrol on Lakeside?',
        details: 'Cars go fast past the bus stop in the mornings. Could we have someone there?',
        area: TicketArea.safety,
        raisedBy: Cast.anita,
        raisedAt: _at(yesterday, 19, 30),
      ),
      Ticket(
        id: 'tic-4',
        title: 'Side gate sticks',
        details: 'Hard to open before the afternoon run.',
        area: TicketArea.building,
        raisedBy: Cast.mbeki,
        raisedAt: _at(yesterday, 14, 28),
        status: TicketStatus.solved,
        replies: [
          TicketReply(
            authorId: Cast.cho,
            text: 'New hinge fitted this morning.',
            at: earlier(9, 30),
          ),
        ],
      ),
    ],
  );
}

List<Applicant> demoApplicants(DateTime now) {
  Applicant a(
    String id,
    String name,
    int grade,
    String guardian,
    int phone,
    int daysAgo,
    AdmissionStage stage, [
    String note = '',
  ]) => Applicant(
    id: id,
    name: name,
    grade: grade,
    guardianName: guardian,
    phone: '+1 303 555 01$phone',
    enquiredOn: addDays(dayOf(now), -daysAgo),
    stage: stage,
    note: note,
  );
  return [
    a(
      'app-1',
      'Ilse Vermeer',
      5,
      'Joost Vermeer',
      11,
      1,
      AdmissionStage.enquiry,
      'Would like a tour',
    ),
    a(
      'app-2',
      'Rohan Pillai',
      6,
      'Anjali Pillai',
      24,
      2,
      AdmissionStage.enquiry,
    ),
    a(
      'app-3',
      'Dina Saleh',
      8,
      'Mona Saleh',
      37,
      4,
      AdmissionStage.enquiry,
      'Moving from abroad next month',
    ),
    a('app-4', 'Toby Marsh', 7, 'Ellen Marsh', 42, 8, AdmissionStage.applied),
    a(
      'app-5',
      'Aria Castellano',
      5,
      'Bruno Castellano',
      58,
      9,
      AdmissionStage.applied,
      'Sibling interested in Grade 7',
    ),
    a('app-6', 'Kenta Mori', 6, 'Yoko Mori', 63, 12, AdmissionStage.applied),
    a(
      'app-7',
      'Zuri Achieng',
      8,
      'Peter Achieng',
      70,
      15,
      AdmissionStage.interview,
      'Loves chemistry',
    ),
    a(
      'app-8',
      'Milo Hartmann',
      5,
      'Lea Hartmann',
      76,
      16,
      AdmissionStage.interview,
    ),
    a(
      'app-9',
      'Sana Mirza',
      7,
      'Bilal Mirza',
      81,
      21,
      AdmissionStage.offered,
      'Waiting for their reply',
    ),
    a(
      'app-10',
      'Finn O\u2019Leary',
      6,
      'Orla O\u2019Leary',
      88,
      30,
      AdmissionStage.enrolled,
    ),
  ];
}

// Leave, cover, meetings, consent ---------------------------------------------

({List<LeaveRequest> requests, List<Cover> covers}) demoLeave(
  DateTime now,
  List<Student> students,
  List<Lesson> lessons,
) {
  final today = isSchoolDay(now) ? dayOf(now) : nextSchoolDay(now);
  final eighth = students
      .where((s) => s.classId == '8B' && s.id != Cast.maya)
      .toList();
  final sick = eighth[3];
  final wedding = eighth[11];
  final requests = [
    LeaveRequest(
      id: 'leave-1',
      personId: wedding.id,
      requestedBy: wedding.guardianIds.first,
      approverId: Cast.okafor,
      kind: LeaveKind.family,
      from: _school(today, 3),
      to: _school(today, 4),
      reason: 'My sister is getting married out of town.',
      requestedAt: _at(_school(today, -1), 20, 10),
    ),
    LeaveRequest(
      id: 'leave-2',
      personId: sick.id,
      requestedBy: sick.guardianIds.first,
      approverId: Cast.okafor,
      kind: LeaveKind.sick,
      from: today,
      to: today,
      reason: 'Fever since last night. Resting at home today.',
      requestedAt: _at(today, 7, 12),
    ),
    LeaveRequest(
      id: 'leave-3',
      personId: Cast.costa,
      requestedBy: Cast.costa,
      approverId: Cast.cho,
      kind: LeaveKind.medical,
      from: _school(today, 1),
      to: _school(today, 1),
      reason: 'Eye check in the morning. I can be back for lesson 5.',
      requestedAt: _at(_school(today, -1), 15, 45),
    ),
    LeaveRequest(
      id: 'leave-4',
      personId: Cast.lindholm,
      requestedBy: Cast.lindholm,
      approverId: Cast.cho,
      kind: LeaveKind.personal,
      from: _school(today, 7),
      to: _school(today, 8),
      reason: 'Moving house. I will leave lesson plans for both days.',
      requestedAt: _at(_school(today, -2), 12, 30),
    ),
    LeaveRequest(
      id: 'leave-5',
      personId: Cast.reyes,
      requestedBy: Cast.reyes,
      approverId: Cast.cho,
      kind: LeaveKind.sick,
      from: today,
      to: today,
      reason: 'Lost my voice. Not ideal for choir.',
      requestedAt: _at(today, 6, 40),
      status: LeaveStatus.approved,
      reply: 'Rest up. We have it covered.',
      decidedAt: _at(today, 6, 55),
    ),
    LeaveRequest(
      id: 'leave-6',
      personId: Cast.leo,
      requestedBy: Cast.anita,
      approverId: Cast.diallo,
      kind: LeaveKind.medical,
      from: _school(today, -12),
      to: _school(today, -12),
      reason: 'Dentist in the morning.',
      requestedAt: _at(_school(today, -14), 18, 20),
      status: LeaveStatus.approved,
      decidedAt: _at(_school(today, -13), 8, 30),
    ),
  ];
  // Mr Reyes is away today. One of his lessons still needs somebody.
  final missed =
      lessons
          .where((l) => l.teacherId == Cast.reyes && l.weekday == today.weekday)
          .toList()
        ..sort((a, b) => a.slot.compareTo(b.slot));
  bool free(String teacher, int slot) => !lessons.any(
    (l) =>
        l.teacherId == teacher && l.weekday == today.weekday && l.slot == slot,
  );
  const stand = [
    Cast.lindholm,
    Cast.moreno,
    Cast.brown,
    Cast.zhang,
    Cast.costa,
  ];
  final covers = [
    for (final (i, l) in missed.indexed)
      Cover(
        id: 'cov-$i',
        date: today,
        classId: l.classId,
        slot: l.slot,
        absentTeacherId: Cast.reyes,
        coverTeacherId: i == missed.length - 1
            ? null
            : stand.where((t) => free(t, l.slot)).firstOrNull,
        note: 'Sick',
      ),
  ];
  return (requests: requests, covers: covers);
}

({List<MeetingSlot> slots, List<ConsentForm> forms}) demoFamily(
  DateTime now,
  List<Student> students,
  List<Staff> staff,
) {
  final day = _school(now, 5);
  final slots = <MeetingSlot>[];
  final lessons = demoLessons();
  for (final t in staff.where((s) => s.role == Role.teacher)) {
    final classes = {
      for (final l in lessons)
        if (l.teacherId == t.id) l.classId,
    };
    // Families of the students they teach, without the parent in the demo, who
    // should find these times empty of their own bookings.
    final families =
        [
          for (final s in students)
            if (classes.contains(s.classId) &&
                s.guardianIds.first != Cast.anita)
              s,
        ]..sort(
          (a, b) => stableHash('${t.id}${a.id}') - stableHash('${t.id}${b.id}'),
        );
    for (var i = 0; i < 12; i++) {
      final slot = MeetingSlot(
        id: 'slot-${t.id}-$i',
        teacherId: t.id,
        startsAt: _at(day, 16, 10 * i),
      );
      // One teacher has no time left, as one always does.
      final taken = t.id == 'tch-petrov' || stableUnit(slot.id) < .38;
      final family = families[i];
      if (t.id == Cast.diallo && i == 2) {
        slots.add(slot.book(Cast.anita, Cast.leo, 'Reading at home'));
      } else if (taken) {
        slots.add(slot.book(family.guardianIds.first, family.id, ''));
      } else {
        slots.add(slot);
      }
    }
  }

  Consent signed(Student s, int daysAgo) => Consent(
    studentId: s.id,
    signedBy: s.guardianIds.first,
    agreed: stableUnit('agree/${s.id}') < .95,
    signedAt: _at(_school(now, -daysAgo), 19, 20),
    signature: const [
      [
        .12,
        .3,
        .2,
        .14,
        .26,
        .32,
        .34,
        .12,
        .42,
        .3,
        .52,
        .2,
        .6,
        .28,
        .74,
        .18,
        .88,
        .24,
      ],
    ],
  );
  final eighth = students.where((s) => s.classId == '8A' || s.classId == '8B');
  final fifth = students.where((s) => s.classId == '5A' || s.classId == '5B');
  final forms = [
    ConsentForm(
      id: 'form-trip',
      title: 'Grade 8 museum trip',
      details:
          'A coach leaves at 8:30 and returns by 4:00. Students need a '
          'packed lunch, water and a warm layer. Staff carry first-aid kits and '
          'any medicine you send in a named bag.',
      classIds: const ['8A', '8B'],
      dueOn: _school(now, 3),
      createdBy: Cast.whitlock,
      answers: [
        for (final s in eighth)
          if (s.id != Cast.maya && stableUnit('sign/${s.id}') < .62)
            signed(s, 1),
      ],
    ),
    ConsentForm(
      id: 'form-swim',
      title: 'Grade 5 swimming week',
      details:
          'Five lessons at the town pool with qualified instructors. Tell us '
          'about any ear or breathing problems in a message to the class teacher.',
      classIds: const ['5A', '5B'],
      dueOn: _school(now, 6),
      createdBy: Cast.brown,
      answers: [
        for (final s in fifth)
          if (s.id != Cast.leo && stableUnit('sign/${s.id}') < .4) signed(s, 1),
      ],
    ),
    ConsentForm(
      id: 'form-photo',
      title: 'Photos in the school newsletter',
      details:
          'We sometimes print photos of school life. First names only, and '
          'never with home details.',
      classIds: [for (final c in demoClasses) c.id],
      dueOn: _school(now, -10),
      createdBy: Cast.mbeki,
      answers: [
        for (final s in students)
          if (stableUnit('photo/${s.id}') < .9 ||
              s.id == Cast.maya ||
              s.id == Cast.leo)
            signed(s, 14),
      ],
    ),
  ];
  return (slots: slots, forms: forms);
}

// Attendance ------------------------------------------------------------------

/// Today's registers. Every class has taken theirs except 8B, which is waiting
/// for the teacher demo account. Whoever is [seen] in school today, in the sick
/// bay or waiting to be collected, is not marked absent.
List<Register> demoRegisters(
  DateTime now,
  List<Student> students, {
  required List<LateArrival> lates,
  required Set<String> seen,
}) {
  if (!isSchoolDay(now) || now.hour * 60 + now.minute < 8 * 60 + 20) {
    return const [];
  }
  final today = dayOf(now);
  final late = {
    for (final l in lates)
      if (sameDay(l.at, today)) l.studentId,
  };
  return [
    for (final (i, c) in demoClasses.indexed)
      if (c.id != '8B')
        Register(
          classId: c.id,
          date: today,
          takenBy: c.homeroomTeacherId,
          takenAt: _at(today, 8, 9 + i),
          marks: {
            for (final s in students.where((s) => s.classId == c.id))
              s.id: late.contains(s.id)
                  ? AttendanceMark.late
                  : s.id != Cast.leo &&
                        !seen.contains(s.id) &&
                        stableUnit('today/${s.id}') > .95
                  ? AttendanceMark.absent
                  : AttendanceMark.present,
          },
        ),
  ];
}

// First notifications ---------------------------------------------------------

List<AppAlert> demoAlerts(DateTime now) {
  final today = dayOf(now);
  var serial = 0;
  AppAlert a(
    String person,
    AlertKind kind,
    int days,
    int hour,
    int minute,
    String title,
    String body,
    String? link, {
    bool read = false,
    String? about,
  }) {
    serial++;
    var at = addDays(today, days).add(Duration(hours: hour, minutes: minute));
    if (at.isAfter(now)) at = now.subtract(Duration(minutes: serial));
    return AppAlert(
      id: 'al-$serial',
      personId: person,
      kind: kind,
      title: title,
      body: body,
      at: at,
      link: link,
      read: read,
      about: about,
    );
  }

  return [
    a(
      Cast.maya,
      AlertKind.grade,
      -1,
      16,
      5,
      'Food web of a rock pool is marked',
      'You got 18 out of 20. Tap to see the red pen.',
      'homework:hw-8b-web',
      about: 'hw-8b-web/${Cast.maya}',
    ),
    a(
      Cast.maya,
      AlertKind.merit,
      -1,
      13,
      20,
      '+3 for you',
      'Great question, from Mr Okafor.',
      'achievements:${Cast.maya}',
    ),
    a(
      Cast.maya,
      AlertKind.homework,
      0,
      8,
      1,
      'Due today',
      'Ratio word problems, by 5:00 pm.',
      'homework:hw-8b-math',
      about: 'hw-8b-math/due',
    ),
    a(
      Cast.maya,
      AlertKind.library,
      -1,
      12,
      0,
      'Due back soon',
      'The Secret Garden is due tomorrow.',
      'library:bk-secret',
      read: true,
    ),
    a(
      Cast.anita,
      AlertKind.bus,
      0,
      7,
      47,
      'The bus reached school',
      'Everyone on board is through the gate.',
      'bus:north',
    ),
    a(
      Cast.anita,
      AlertKind.fee,
      -1,
      9,
      0,
      'Instalment 4 is due soon',
      'Two invoices are waiting, for Maya and Leo.',
      'fees',
    ),
    a(
      Cast.anita,
      AlertKind.grade,
      -1,
      16,
      5,
      "Maya's homework came back",
      'Food web of a rock pool: 18 out of 20.',
      'homework:hw-8b-web/${Cast.maya}',
      about: 'hw-8b-web/${Cast.maya}',
    ),
    a(
      Cast.anita,
      AlertKind.event,
      -1,
      14,
      30,
      'Please sign: Grade 8 museum trip',
      'A coach leaves at 8:30 and returns by 4:00.',
      'consents:form-trip',
    ),
    a(
      Cast.anita,
      AlertKind.library,
      0,
      8,
      30,
      "Leo's library book is overdue",
      'Treasure Island, 2 days late.',
      'library:bk-treasure',
      read: true,
    ),
    a(
      Cast.okafor,
      AlertKind.help,
      0,
      9,
      53,
      'Maya Fernandes has a question',
      'In the lab write-up, should I include the trial that went wrong?',
      'questions:ask-1',
    ),
    a(
      Cast.okafor,
      AlertKind.leave,
      0,
      7,
      12,
      'Leave request',
      'One student is unwell today.',
      'leave:leave-2',
      about: 'leave-2',
    ),
    a(
      Cast.okafor,
      AlertKind.homework,
      -1,
      20,
      14,
      'New work to mark',
      'States of matter in your kitchen, 8A.',
      'marking',
      read: true,
    ),
    a(
      Cast.cho,
      AlertKind.leave,
      -1,
      15,
      45,
      'Leave request for Mr Costa',
      '1 school day. Eye check in the morning.',
      'leave:leave-3',
      about: 'leave-3',
    ),
    a(
      Cast.cho,
      AlertKind.help,
      -1,
      19,
      30,
      'New request: Crossing patrol on Lakeside?',
      'From Anita Fernandes.',
      'helpdesk:tic-3',
    ),
    a(
      Cast.cho,
      AlertKind.visitor,
      -1,
      11,
      20,
      'New enquiry for Grade 5',
      'Ilse Vermeer, from Joost Vermeer.',
      'admissions',
      read: true,
    ),
    a(
      Cast.bell,
      AlertKind.fee,
      0,
      8,
      40,
      'A parent paid',
      'Instalment 4 of 4, by card.',
      'invoices',
    ),
    a(
      Cast.duarte,
      AlertKind.library,
      -1,
      12,
      10,
      'A student reserved a book',
      'The Hound of the Baskervilles',
      'reservations',
    ),
    a(
      Cast.nowak,
      AlertKind.message,
      0,
      9,
      40,
      'Ms Mbeki',
      'Fixed! Give it a push and it glides.',
      'chat:ch-nowak-mbeki',
    ),
    a(
      Cast.mbeki,
      AlertKind.visitor,
      0,
      8,
      15,
      'Early pickup at 11:30',
      'A Grade 7 student is leaving for the dentist.',
      'passes:pass-1',
    ),
    a(
      Cast.mbeki,
      AlertKind.help,
      -1,
      14,
      5,
      'New request: Lab 2 tap will not stop dripping',
      'From Mr Okafor.',
      'helpdesk:tic-1',
      read: true,
    ),
  ];
}
