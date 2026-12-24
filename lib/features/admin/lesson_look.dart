import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Dark ink, for the one subject colour that is too light for white.
const _ink = Color(0xFF14171F);

final _looks = <String, ({Color fill, Color ink})>{};

/// A subject's colour as a tile that small text can be written on.
///
/// Most subject colours are a little too light for white text, so they are
/// deepened until it reads well. Yellow stays yellow and takes dark ink. The
/// result does not depend on the theme: a tile carries its own background.
({Color fill, Color ink}) tileLook(String subjectId) =>
    _looks.putIfAbsent(subjectId, () {
      final color = SubjectLook.of(subjectId).color;
      if (color.computeLuminance() > .34) return (fill: color, ink: _ink);
      final hsl = HSLColor.fromColor(color);
      var lightness = hsl.lightness;
      var fill = color;
      while (contrast(fill, Colors.white) < 4.6 && lightness > .1) {
        lightness -= .01;
        fill = hsl.withLightness(lightness).toColor();
      }
      return (fill: fill, ink: Colors.white);
    });

/// How far apart two colours are, from 1 to 21. Small text needs 4.5.
double contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return math.max(x, y) / math.min(x, y);
}

/// A subject name short enough for a narrow column.
String shortSubject(String subjectId) => switch (subjectId) {
  'geography' => 'Geog',
  'computing' => 'Comp',
  _ => DirectoryStore.subject(subjectId).name,
};
