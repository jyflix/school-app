/// Small helpers so models can read and write JSON without code generation.
typedef Json = Map<String, Object?>;

extension JsonRead on Json {
  String str(String key) => this[key]! as String;
  String? strOr(String key) => this[key] as String?;
  int integer(String key) => (this[key]! as num).toInt();
  int? integerOr(String key) => (this[key] as num?)?.toInt();
  double real(String key) => (this[key]! as num).toDouble();
  double? realOr(String key) => (this[key] as num?)?.toDouble();
  bool flag(String key) => (this[key] as bool?) ?? false;
  DateTime date(String key) => DateTime.parse(str(key));
  DateTime? dateOr(String key) {
    final raw = strOr(key);
    return raw == null ? null : DateTime.parse(raw);
  }

  List<String> strings(String key) =>
      ((this[key] as List<Object?>?) ?? const []).cast<String>().toList();

  List<T> list<T>(String key, T Function(Json) read) => [
    for (final item in (this[key] as List<Object?>?) ?? const [])
      read((item! as Map).cast<String, Object?>()),
  ];

  Json object(String key) => ((this[key] as Map?) ?? const <String, Object?>{})
      .cast<String, Object?>();
}

/// Midnight on the same calendar day.
DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// Calendar-safe day arithmetic (never drifts across daylight-saving changes).
DateTime addDays(DateTime t, int days) =>
    DateTime(t.year, t.month, t.day + days, t.hour, t.minute, t.second);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Whole calendar days from [from] to [to]; negative when [to] is earlier.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

bool isSchoolDay(DateTime t) => t.weekday <= DateTime.friday;

/// `Monday` to `Friday`, by [DateTime.weekday].
String weekdayName(int weekday) =>
    const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'][weekday - 1];

/// The Monday of the week [t] falls in. At a weekend, of the week that is
/// ending.
DateTime mondayOf(DateTime t) => addDays(dayOf(t), 1 - t.weekday);

/// Monday to Friday of the week [t] falls in. At a weekend, of the week ahead.
List<DateTime> schoolWeek(DateTime t) {
  final day = dayOf(t);
  final monday = day.weekday > DateTime.friday
      ? addDays(day, 8 - day.weekday)
      : addDays(day, 1 - day.weekday);
  return [for (var i = 0; i < 5; i++) addDays(monday, i)];
}

/// The next Monday-to-Friday date after [t].
DateTime nextSchoolDay(DateTime t) {
  var d = addDays(dayOf(t), 1);
  while (!isSchoolDay(d)) {
    d = addDays(d, 1);
  }
  return d;
}

/// A stable `yyyy-MM-dd` key for maps.
String dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-'
    '${t.month.toString().padLeft(2, '0')}-'
    '${t.day.toString().padLeft(2, '0')}';
