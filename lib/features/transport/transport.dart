import '../../app/nav.dart';
import 'check/check_page.dart';
import 'family/bus_page.dart';
import 'office/route_page.dart';
import 'office/routes_page.dart';
import 'riders/riders_page.dart';
import 'trip/trip_page.dart';

export 'driver_today.dart' show DriverToday;
export 'office/alarm_banner.dart' show BusAlarms;

/// Pages for this part of the app.
final transportPages = <Feature, PageBuilder>{
  Feature.trip: (_) => const TripPage(),
  Feature.riders: (_) => const RidersPage(),
  Feature.vehicleCheck: (_) => const CheckPage(),
  Feature.bus: (routeId) => BusPage(routeId: routeId),
  Feature.transport: (routeId) =>
      routeId == null ? const RoutesPage() : RoutePage(routeId),
};
