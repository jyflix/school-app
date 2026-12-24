import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// One thing to look at on the walk round the bus.
class CheckItem {
  const CheckItem(this.name, this.icon, this.at, this.look);

  /// As it is saved. Always one of [TransportStore.checklist].
  final String name;
  final IconData icon;

  /// Where its point sits on the drawing, which is [BusSide.size].
  final Offset at;

  /// What to look for.
  final String look;

  /// In walking order: once round the outside, then in through the door.
  static const walk = [
    CheckItem(
      'Lights and indicators',
      Symbols.lightbulb_rounded,
      Offset(325, 130),
      'All of them work and are clean',
    ),
    CheckItem(
      'Brakes',
      Symbols.adjust_rounded,
      Offset(258, 162),
      'The bus holds still and stops straight',
    ),
    CheckItem(
      'Tyres and wheels',
      Symbols.tire_repair_rounded,
      Offset(78, 162),
      'Firm, with good tread and no cuts',
    ),
    CheckItem(
      'Mirrors and windows',
      Symbols.window_rounded,
      Offset(240, 70),
      'Clean, whole and set for you',
    ),
    CheckItem(
      'Doors and emergency exit',
      Symbols.sensor_door_rounded,
      Offset(304, 72),
      'They open and close freely',
    ),
    CheckItem(
      'Seat belts',
      Symbols.airline_seat_recline_normal_rounded,
      Offset(176, 70),
      'Every one clicks and holds',
    ),
    CheckItem(
      'First-aid kit',
      Symbols.medical_services_rounded,
      Offset(206, 126),
      'In its place, sealed and in date',
    ),
    CheckItem(
      'Fire extinguisher',
      Symbols.fire_extinguisher_rounded,
      Offset(136, 126),
      'In its place, needle in the green',
    ),
  ];
}
