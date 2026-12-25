import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'contact_row.dart';

/// Who drives a route and how to reach them, or that nobody does yet.
class DriverRow extends StatelessWidget {
  const DriverRow(this.route, {super.key, this.detail});

  final BusRoute route;

  /// What is said of the driver. Their phone number when it is not given.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final driver = context.watch<TransportStore>().driverOf(route);
    if (driver != null) {
      return ContactRow(driver, detail: detail ?? driver.phone);
    }
    return RowTile(
      leading: SizedBox.square(
        dimension: 48,
        child: Icon(
          Symbols.person_off_rounded,
          color: context.colors.warnText,
          size: 28,
        ),
      ),
      title: 'No driver yet',
      subtitle: '${directory.nameOf(route.driverId)} has left the school.',
    );
  }
}
