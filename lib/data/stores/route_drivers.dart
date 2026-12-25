import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'directory_store.dart';
import 'handover.dart';
import 'inbox_store.dart';
import 'store.dart';

/// The bus routes and who drives them.
mixin RouteDrivers on SchoolStore {
  DirectoryStore get directory;
  InboxStore get inbox;
  List<Student> riders(String routeId, {String? stopId});

  List<BusRoute> _routes = [];
  final _drivers = Handover();

  /// The routes there are to begin with.
  @protected
  void openRoutes(List<BusRoute> routes) => _routes = [...routes];

  Json driversToJson() => {
    'drivers': {for (final r in _routes) r.id: r.driverId},
    'handovers': _drivers.toJson(),
  };

  void restoreDrivers(Json json) {
    final saved = json.object('drivers');
    _routes = [
      for (final r in _routes) r.copyWith(driverId: saved.strOr(r.id)),
    ];
    _drivers.restore(json.object('handovers'));
  }

  List<BusRoute> get routes => _routes;
  BusRoute route(String id) => _routes.firstWhere((r) => r.id == id);
  BusRoute? routeOfDriver(String driverId) =>
      _routes.where((r) => r.driverId == driverId).firstOrNull;

  bool _here(String id) => directory.find(id)?.active ?? false;

  /// Who drives a route, or null while the last one has left and nobody has
  /// taken over.
  Person? driverOf(BusRoute route) =>
      _here(route.driverId) ? directory.person(route.driverId) : null;

  /// The drivers without a route of their own.
  List<Staff> get freeDrivers => [
    for (final s in directory.staffMembers)
      if (s.role == Role.driver && routeOfDriver(s.id) == null) s,
  ];

  /// Gives a route to another driver. They hear, and so does everyone who rides
  /// on it, their parents, and whoever drove it until now.
  void giveRoute(String routeId, String driverId, {required String by}) {
    final r = route(routeId);
    if (r.driverId == driverId) return;
    commit(
      () => _routes = replaceWhere(
        _routes,
        (r) => r.id == routeId,
        (r) => r.copyWith(driverId: driverId),
      ),
    );
    final about = '$routeId/driver';
    final families = {
      for (final s in riders(routeId)) ...[s.id, ...s.guardianIds],
    };
    final hear = _drivers
        .pass(inbox, about, from: r.driverId, to: driverId, others: families)
        .where((id) => id != by && _here(id));
    void tell(bool Function(String) whom, String title, String body) {
      // Families have a page about the bus, drivers one about their runs.
      for (final family in [true, false]) {
        inbox.notify(
          hear.where((id) => whom(id) && families.contains(id) == family),
          kind: AlertKind.bus,
          title: title,
          body: body,
          link: family ? 'bus:$routeId' : 'trip',
          about: about,
        );
      }
    }

    final who = directory.nameOf(by);
    // Given back to someone who has left, when it was the wrong person.
    if (!_here(driverId)) {
      return tell(
        (_) => true,
        'The ${r.name} has no driver yet',
        '$who is still looking.',
      );
    }
    tell(
      (id) => id == driverId,
      'You drive the ${r.name} now',
      '$who chose you.',
    );
    tell(
      (id) => id != driverId,
      '${directory.nameOf(driverId)} drives the ${r.name} now',
      'It runs at the same times as before.',
    );
  }
}
