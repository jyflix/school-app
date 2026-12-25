import 'dart:convert';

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

/// What the device keeps of a school, by store.
Map<String, String> savedForm(School school) => {
  for (final store in school.stores) store.key: jsonEncode(store.toJson()),
};

/// The same school after the app was closed and opened again.
School reopened(School school) {
  final saved = savedForm(school);
  final again = demoSchool(school.clock.now);
  for (final store in again.stores) {
    store.restore((jsonDecode(saved[store.key]!) as Map).cast());
  }
  return again;
}
