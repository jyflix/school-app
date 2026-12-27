import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Where the roles stand around the sundial: in a wide curve under its fin,
/// like the hours of a dial. The first is at its left end, the last at its
/// right, and each is as far from the next as any other.
class RoleRing {
  RoleRing({
    required this.foot,
    required this.across,
    required this.down,
    required double start,
    required this.count,
  }) {
    // Even steps of the angle would crowd some of them together, so the places
    // are counted off along the curve.
    var length = 0.0;
    var last = _on(0);
    for (var i = 0; i <= _steps; i++) {
      final at = _on(math.pi * i / _steps);
      length += (at - last).distance;
      last = at;
      _lengths.add(length);
    }
    var i = 0;
    while (i < _steps ~/ 2 && _on(math.pi * i / _steps).dy - foot.dy < start) {
      i++;
    }
    _lead = _lengths[i];
  }

  /// The foot of the fin, in the middle of the curve.
  final Offset foot;

  /// Half the width of the curve, and its depth.
  final double across;
  final double down;
  final int count;

  static const _steps = 180;

  /// Fuller than half an oval, which gets too narrow at the bottom.
  static const _fullness = 2.6;

  final _lengths = <double>[];

  /// How much of the curve is left free before the first and after the last.
  late final double _lead;

  /// Between one role and the next, along the curve.
  double get step => (_lengths.last - 2 * _lead) / (count - 1);

  Offset _on(double angle) {
    final c = math.cos(angle), s = math.sin(angle);
    double part(double v) => math.pow(v.abs(), 2 / _fullness).toDouble();
    return foot + Offset(-c.sign * part(c) * across, part(s) * down);
  }

  /// Where a role stands by its place, counted from 0. Between two whole numbers
  /// is on the way from one to the other, and past the ends the curve goes on to
  /// the horizon.
  Offset at(double place) {
    final want = (_lead + place * step).clamp(0.0, _lengths.last);
    var i = 1;
    while (i < _steps && _lengths[i] < want) {
      i++;
    }
    final from = _lengths[i - 1], to = _lengths[i];
    final part = to == from ? 0.0 : (want - from) / (to - from);
    return _on(math.pi * (i - 1 + part) / _steps);
  }
}
