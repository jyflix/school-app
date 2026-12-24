import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// The colour a route has wherever several are shown side by side.
Color routeColor(BuildContext context, TransportStore transport, String id) {
  final series = context.colors.series;
  final i = transport.routes.indexWhere((r) => r.id == id);
  return series[i % series.length];
}
