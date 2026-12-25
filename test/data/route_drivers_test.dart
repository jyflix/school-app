import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

/// Who drives a bus, and who hears when that changes.
void main() {
  late School s;
  setUp(() => s = demoSchool());

  BusRoute north() => s.transport.route('north');
  List<String> titles(String id) => [
    for (final a in s.inbox.forPerson(id)) a.title,
  ];
  Staff hire(String name) => s.directory.hire(
    name: name,
    role: Role.driver,
    title: 'Bus driver',
    phone: '+1 642 555 0101',
    monthlyPay: 300000,
  );

  test('a bus has nobody once its driver has left, until they are back', () {
    expect(s.transport.driverOf(north())?.id, Cast.nowak);
    s.directory.setActive(Cast.nowak, active: false);
    expect(s.transport.driverOf(north()), isNull);
    s.directory.setActive(Cast.nowak, active: true);
    expect(s.transport.driverOf(north())?.id, Cast.nowak);
    expect(s.transport.routeOfDriver(Cast.nowak)?.id, 'north');
  });

  test('another driver takes a bus over, and everyone on it hears once', () {
    s.directory.setActive(Cast.nowak, active: false);
    final lind = hire('Rosa Lind');
    expect(s.transport.freeDrivers.map((d) => d.id), [lind.id]);

    s.transport.giveRoute('north', lind.id, by: Cast.cho);
    expect(s.transport.driverOf(north())?.id, lind.id);
    expect(s.transport.routeOfDriver(lind.id)?.id, 'north');
    expect(s.transport.freeDrivers, isEmpty);
    expect(titles(lind.id), ['You drive the North loop now']);
    for (final rider in s.transport.riders('north')) {
      for (final id in [rider.id, ...rider.guardianIds]) {
        expect(
          titles(id).where((t) => t == 'Rosa Lind drives the North loop now'),
          hasLength(1),
          reason: id,
        );
      }
    }

    // It is still so after a restart, and when the old driver comes back.
    final later = demoSchool()
      ..directory.restore(_saved(s.directory))
      ..transport.restore(_saved(s.transport));
    expect(later.transport.routeOfDriver(lind.id)?.id, 'north');
    s.directory.setActive(Cast.nowak, active: true);
    expect(s.transport.routeOfDriver(Cast.nowak), isNull);
    expect(s.transport.freeDrivers.map((d) => d.id), [Cast.nowak]);
  });

  test('a bus given to the wrong driver and taken back is no news', () {
    s.directory.setActive(Cast.nowak, active: false);
    final before = titles(Cast.anita);
    final lind = hire('Rosa Lind');
    s.transport.giveRoute('north', lind.id, by: Cast.cho);
    s = reopened(s);
    s.transport.giveRoute('north', Cast.nowak, by: Cast.cho);
    expect(s.transport.driverOf(north()), isNull);
    expect(titles(lind.id), isEmpty);
    expect(titles(Cast.anita), before);
  });

  test('a bus given to two drivers in a row, and taken back once, is news to '
      'all', () {
    final [lind, coach] = [hire('Rosa Lind'), hire('Cy Coach')];
    s.transport
      ..giveRoute('north', lind.id, by: Cast.cho)
      ..giveRoute('north', coach.id, by: Cast.cho);
    for (final id in [Cast.nowak, Cast.anita, Cast.leo]) {
      expect(titles(id).first, 'Cy Coach drives the North loop now');
    }
    s.transport.giveRoute('north', lind.id, by: Cast.cho);
    for (final id in [Cast.nowak, Cast.anita, Cast.leo]) {
      expect(titles(id).first, 'Rosa Lind drives the North loop now');
    }
    expect(titles(lind.id), ['You drive the North loop now']);
    expect(titles(coach.id), isEmpty);
  });

  test('a driver who has left is not told who takes the bus', () {
    s.directory.setActive(Cast.nowak, active: false);
    final before = titles(Cast.nowak);
    s.transport.setTravelling(
      s.transport.trip('north', TripRun.afternoon),
      s.transport.riders('north').first.id,
      travelling: false,
      by: Cast.anita,
    );
    expect(titles(Cast.nowak), before);
  });
}

Json _saved(SchoolStore store) =>
    (jsonDecode(jsonEncode(store.toJson())) as Map).cast();
