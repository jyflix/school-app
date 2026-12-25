import 'json.dart';

enum Genre {
  adventure('Adventure'),
  classic('Classics'),
  fantasy('Fantasy'),
  mystery('Mystery'),
  science('Science'),
  history('History'),
  poetry('Poetry'),
  biography('Biography');

  const Genre(this.label);
  final String label;
}

final class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.genre,
    required this.year,
    required this.pages,
    required this.shelf,
    required this.copies,
    required this.blurb,
  });

  final String id;
  final String title;
  final String author;
  final Genre genre;
  final int year;
  final int pages;
  final String shelf;

  /// Copies the library owns, on the shelf or not. None once the book has been
  /// taken off the shelves for good. Then only its loans still speak of it.
  final int copies;
  final String blurb;

  Book copyWith({String? id, int? copies}) => Book(
    id: id ?? this.id,
    title: title,
    author: author,
    genre: genre,
    year: year,
    pages: pages,
    shelf: shelf,
    copies: copies ?? this.copies,
    blurb: blurb,
  );

  Json toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'genre': genre.name,
    'year': year,
    'pages': pages,
    'shelf': shelf,
    'copies': copies,
    'blurb': blurb,
  };

  factory Book.fromJson(Json j) => Book(
    id: j.str('id'),
    title: j.str('title'),
    author: j.str('author'),
    genre: Genre.values.byName(j.str('genre')),
    year: j.integer('year'),
    pages: j.integer('pages'),
    shelf: j.str('shelf'),
    copies: j.integer('copies'),
    blurb: j.str('blurb'),
  );
}

final class Loan {
  const Loan({
    required this.id,
    required this.bookId,
    required this.personId,
    required this.issuedOn,
    required this.dueOn,
    this.returnedOn,
    this.renewals = 0,
    this.fine = 0,
  });

  final String id;
  final String bookId;
  final String personId;
  final DateTime issuedOn;
  final DateTime dueOn;
  final DateTime? returnedOn;
  final int renewals;

  /// Fine settled when the book came back, in minor units.
  final int fine;

  bool get isOut => returnedOn == null;
  int daysLate(DateTime now) {
    final late = daysBetween(dueOn, returnedOn ?? now);
    return late > 0 ? late : 0;
  }

  Loan copyWith({
    DateTime? dueOn,
    DateTime? returnedOn,
    int? renewals,
    int? fine,
  }) => Loan(
    id: id,
    bookId: bookId,
    personId: personId,
    issuedOn: issuedOn,
    dueOn: dueOn ?? this.dueOn,
    returnedOn: returnedOn ?? this.returnedOn,
    renewals: renewals ?? this.renewals,
    fine: fine ?? this.fine,
  );

  Json toJson() => {
    'id': id,
    'bookId': bookId,
    'personId': personId,
    'issuedOn': issuedOn.toIso8601String(),
    'dueOn': dueOn.toIso8601String(),
    'returnedOn': returnedOn?.toIso8601String(),
    'renewals': renewals,
    'fine': fine,
  };

  factory Loan.fromJson(Json j) => Loan(
    id: j.str('id'),
    bookId: j.str('bookId'),
    personId: j.str('personId'),
    issuedOn: j.date('issuedOn'),
    dueOn: j.date('dueOn'),
    returnedOn: j.dateOr('returnedOn'),
    renewals: j.integer('renewals'),
    fine: j.integer('fine'),
  );
}

/// A place in the queue for a book.
final class Reservation {
  const Reservation({
    required this.id,
    required this.bookId,
    required this.personId,
    required this.at,
    this.ready = false,
    this.fromLoan,
  });

  final String id;
  final String bookId;
  final String personId;
  final DateTime at;

  /// True once a copy is waiting at the desk.
  final bool ready;

  /// The loan that brought this copy back, if it was not on the shelf.
  final String? fromLoan;

  Reservation markReady({String? fromLoan}) => Reservation(
    id: id,
    bookId: bookId,
    personId: personId,
    at: at,
    ready: true,
    fromLoan: fromLoan,
  );

  /// Back in line, when the copy was not there after all.
  Reservation markWaiting() =>
      Reservation(id: id, bookId: bookId, personId: personId, at: at);

  Json toJson() => {
    'id': id,
    'bookId': bookId,
    'personId': personId,
    'at': at.toIso8601String(),
    'ready': ready,
    'fromLoan': fromLoan,
  };

  factory Reservation.fromJson(Json j) => Reservation(
    id: j.str('id'),
    bookId: j.str('bookId'),
    personId: j.str('personId'),
    at: j.date('at'),
    ready: j.flag('ready'),
    fromLoan: j.strOr('fromLoan'),
  );
}

/// A stop on a bus route. [x] and [y] place it on the drawn map, from 0 to 1.
final class BusStop {
  const BusStop({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    required this.morning,
    required this.afternoon,
  });

  final String id;
  final String name;
  final double x;
  final double y;

  /// Scheduled times, minutes after midnight.
  final int morning;
  final int afternoon;

  /// When the timetable has the bus here, in minutes after midnight.
  int minuteOn(TripRun run) => run == TripRun.morning ? morning : afternoon;

  Json toJson() => {
    'id': id,
    'name': name,
    'x': x,
    'y': y,
    'morning': morning,
    'afternoon': afternoon,
  };

  factory BusStop.fromJson(Json j) => BusStop(
    id: j.str('id'),
    name: j.str('name'),
    x: j.real('x'),
    y: j.real('y'),
    morning: j.integer('morning'),
    afternoon: j.integer('afternoon'),
  );
}

final class BusRoute {
  const BusRoute({
    required this.id,
    required this.name,
    required this.plate,
    required this.driverId,
    required this.capacity,
    required this.stops,
  });

  final String id;
  final String name;
  final String plate;
  final String driverId;
  final int capacity;

  /// In morning order. The school itself is always the last stop.
  final List<BusStop> stops;

  BusStop? stop(String? id) {
    for (final s in stops) {
      if (s.id == id) return s;
    }
    return null;
  }

  BusRoute copyWith({String? driverId}) => BusRoute(
    id: id,
    name: name,
    plate: plate,
    driverId: driverId ?? this.driverId,
    capacity: capacity,
    stops: stops,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'plate': plate,
    'driverId': driverId,
    'capacity': capacity,
    'stops': [for (final s in stops) s.toJson()],
  };

  factory BusRoute.fromJson(Json j) => BusRoute(
    id: j.str('id'),
    name: j.str('name'),
    plate: j.str('plate'),
    driverId: j.str('driverId'),
    capacity: j.integer('capacity'),
    stops: j.list('stops', BusStop.fromJson),
  );
}

enum TripRun { morning, afternoon }

enum TripState { waiting, running, finished }

/// One run of one route on one day.
final class Trip {
  const Trip({
    required this.routeId,
    required this.date,
    required this.run,
    this.state = TripState.waiting,
    this.stopIndex = 0,
    this.moving = false,
    this.departedAt,
    this.finishedAt,
    this.delayMinutes = 0,
    this.delayReason = '',
    this.boarded = const {},
    this.dropped = const {},
    this.skipped = const {},
    this.left = const {},
  });

  final String routeId;
  final DateTime date;
  final TripRun run;
  final TripState state;

  /// The stop the bus is at or driving towards, in travel order.
  final int stopIndex;

  /// True between stops, false while the bus is standing at [stopIndex].
  final bool moving;

  /// When the bus last left a stop. Drives the live position on the map.
  final DateTime? departedAt;
  final DateTime? finishedAt;
  final int delayMinutes;
  final String delayReason;
  final Set<String> boarded;
  final Set<String> dropped;

  /// Riders marked as not travelling today.
  final Set<String> skipped;

  /// Riders the bus left without, unless they got on later.
  final Set<String> left;

  String get id => '$routeId-${dayKey(date)}-${run.name}';

  Trip copyWith({
    TripState? state,
    int? stopIndex,
    bool? moving,
    DateTime? departedAt,
    DateTime? finishedAt,
    int? delayMinutes,
    String? delayReason,
    Set<String>? boarded,
    Set<String>? dropped,
    Set<String>? skipped,
    Set<String>? left,
  }) => Trip(
    routeId: routeId,
    date: date,
    run: run,
    state: state ?? this.state,
    stopIndex: stopIndex ?? this.stopIndex,
    moving: moving ?? this.moving,
    departedAt: departedAt ?? this.departedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    delayMinutes: delayMinutes ?? this.delayMinutes,
    delayReason: delayReason ?? this.delayReason,
    boarded: boarded ?? this.boarded,
    dropped: dropped ?? this.dropped,
    skipped: skipped ?? this.skipped,
    left: left ?? this.left,
  );

  Json toJson() => {
    'routeId': routeId,
    'date': date.toIso8601String(),
    'run': run.name,
    'state': state.name,
    'stopIndex': stopIndex,
    'moving': moving,
    'departedAt': departedAt?.toIso8601String(),
    'finishedAt': finishedAt?.toIso8601String(),
    'delayMinutes': delayMinutes,
    'delayReason': delayReason,
    'boarded': boarded.toList(),
    'dropped': dropped.toList(),
    'skipped': skipped.toList(),
    'left': left.toList(),
  };

  factory Trip.fromJson(Json j) => Trip(
    routeId: j.str('routeId'),
    date: j.date('date'),
    run: TripRun.values.byName(j.str('run')),
    state: TripState.values.byName(j.str('state')),
    stopIndex: j.integer('stopIndex'),
    moving: j.flag('moving'),
    departedAt: j.dateOr('departedAt'),
    finishedAt: j.dateOr('finishedAt'),
    delayMinutes: j.integer('delayMinutes'),
    delayReason: j.str('delayReason'),
    boarded: j.strings('boarded').toSet(),
    dropped: j.strings('dropped').toSet(),
    skipped: j.strings('skipped').toSet(),
    left: j.strings('left').toSet(),
  );
}

/// A driver's call for help, from the first press until somebody in the office
/// has dealt with it.
final class BusAlarm {
  const BusAlarm({
    required this.id,
    required this.routeId,
    required this.driverId,
    required this.at,
    required this.said,
    this.dealtBy,
    this.dealtAt,
  });

  final String id;
  final String routeId;
  final String driverId;
  final DateTime at;

  /// Where the bus was, then whatever the driver added.
  final List<String> said;

  /// Who in the office has it, and since when.
  final String? dealtBy;
  final DateTime? dealtAt;

  bool get isOpen => dealtBy == null;

  BusAlarm add(String words) => BusAlarm(
    id: id,
    routeId: routeId,
    driverId: driverId,
    at: at,
    said: [...said, words],
  );

  BusAlarm deal(String by, DateTime at) => BusAlarm(
    id: id,
    routeId: routeId,
    driverId: driverId,
    at: this.at,
    said: said,
    dealtBy: by,
    dealtAt: at,
  );

  BusAlarm reopen() => BusAlarm(
    id: id,
    routeId: routeId,
    driverId: driverId,
    at: at,
    said: said,
  );

  Json toJson() => {
    'id': id,
    'routeId': routeId,
    'driverId': driverId,
    'at': at.toIso8601String(),
    'said': said,
    'dealtBy': dealtBy,
    'dealtAt': dealtAt?.toIso8601String(),
  };

  factory BusAlarm.fromJson(Json j) => BusAlarm(
    id: j.str('id'),
    routeId: j.str('routeId'),
    driverId: j.str('driverId'),
    at: j.date('at'),
    said: j.strings('said'),
    dealtBy: j.strOr('dealtBy'),
    dealtAt: j.dateOr('dealtAt'),
  );
}

/// The driver's walk-round before setting off.
final class VehicleCheck {
  const VehicleCheck({
    required this.routeId,
    required this.date,
    required this.passed,
    required this.fuelPercent,
    required this.odometer,
    this.note = '',
  });

  final String routeId;
  final DateTime date;

  /// Checklist item to pass or fail.
  final Map<String, bool> passed;
  final int fuelPercent;
  final int odometer;
  final String note;

  bool get allClear => passed.values.every((ok) => ok);

  Json toJson() => {
    'routeId': routeId,
    'date': date.toIso8601String(),
    'passed': passed,
    'fuelPercent': fuelPercent,
    'odometer': odometer,
    'note': note,
  };

  factory VehicleCheck.fromJson(Json j) => VehicleCheck(
    routeId: j.str('routeId'),
    date: j.date('date'),
    passed: {
      for (final e in j.object('passed').entries) e.key: e.value! as bool,
    },
    fuelPercent: j.integer('fuelPercent'),
    odometer: j.integer('odometer'),
    note: j.str('note'),
  );
}

enum DishKind { main, side, drink, treat }

final class Dish {
  const Dish({
    required this.id,
    required this.name,
    required this.kind,
    required this.price,
    this.contains = const [],
    this.vegetarian = false,
  });

  final String id;
  final String name;
  final DishKind kind;
  final int price;

  /// Allergens, matched against a student's allergies.
  final List<String> contains;
  final bool vegetarian;

  Json toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'price': price,
    'contains': contains,
    'vegetarian': vegetarian,
  };

  factory Dish.fromJson(Json j) => Dish(
    id: j.str('id'),
    name: j.str('name'),
    kind: DishKind.values.byName(j.str('kind')),
    price: j.integer('price'),
    contains: j.strings('contains'),
    vegetarian: j.flag('vegetarian'),
  );
}

/// A lunch ordered ahead for one day.
final class MealOrder {
  const MealOrder({
    required this.id,
    required this.studentId,
    required this.date,
    required this.dishIds,
    required this.total,
  });

  final String id;
  final String studentId;
  final DateTime date;
  final List<String> dishIds;
  final int total;

  Json toJson() => {
    'id': id,
    'studentId': studentId,
    'date': date.toIso8601String(),
    'dishIds': dishIds,
    'total': total,
  };

  factory MealOrder.fromJson(Json j) => MealOrder(
    id: j.str('id'),
    studentId: j.str('studentId'),
    date: j.date('date'),
    dishIds: j.strings('dishIds'),
    total: j.integer('total'),
  );
}

/// Money in or out of a student's canteen wallet. Positive is a top-up.
final class WalletEntry {
  const WalletEntry({
    required this.studentId,
    required this.label,
    required this.amount,
    required this.at,
  });

  final String studentId;
  final String label;
  final int amount;
  final DateTime at;

  Json toJson() => {
    'studentId': studentId,
    'label': label,
    'amount': amount,
    'at': at.toIso8601String(),
  };

  factory WalletEntry.fromJson(Json j) => WalletEntry(
    studentId: j.str('studentId'),
    label: j.str('label'),
    amount: j.integer('amount'),
    at: j.date('at'),
  );
}
