import 'package:school_app/data/data.dart';

/// A Tuesday, in the middle of lesson 3.
final tuesday = DateTime(2026, 3, 17, 10, 24);

/// A demo school frozen at [at].
School demoSchool([DateTime? at]) =>
    School.demo(SchoolClock.fixed(at ?? tuesday));

/// A demo school whose clock the test can move.
(School, void Function(Duration)) tickingSchool([DateTime? at]) {
  var now = at ?? tuesday;
  final clock = SchoolClock(source: () => now, realTime: true);
  return (School.demo(clock), (d) => now = now.add(d));
}
