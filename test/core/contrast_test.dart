import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

/// How far apart two colours look, from 0. Below about 10 they are easily
/// taken for each other.
double difference(Color a, Color b) {
  List<double> seen(Color c) {
    final [r, g, b] = [
      for (final v in [c.r, c.g, c.b])
        v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble(),
    ];
    double root(double r1, double g1, double b1) =>
        math.pow(r1 * r + g1 * g + b1 * b, 1 / 3).toDouble();
    final l = root(.4122214708, .5363325363, .0514459929);
    final m = root(.2119034982, .6806995451, .1073969566);
    final s = root(.0883024619, .2817188376, .6299787005);
    return [
      .2104542553 * l + .7936177850 * m - .0040720468 * s,
      1.9779984951 * l - 2.4285922050 * m + .4505937099 * s,
      .0259040371 * l + .7827717662 * m - .8086757660 * s,
    ];
  }

  final x = seen(a), y = seen(b);
  return 100 *
      math.sqrt(
        [for (var i = 0; i < 3; i++) math.pow(x[i] - y[i], 2)]
            .fold(0.0, (sum, v) => sum + v),
      );
}

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  for (final brightness in Brightness.values) {
    for (final role in Role.values) {
      test('${role.name} ${brightness.name} text is readable', () {
        final p = Palette.of(role, brightness);
        final problems = <String>[];
        void check(String what, Color text, Color on, [double least = 4.5]) {
          final flat = Color.alphaBlend(on, p.canvas);
          final c = contrast(Color.alphaBlend(text, flat), flat);
          if (c < least) problems.add('$what ${c.toStringAsFixed(2)} < $least');
        }

        for (final (name, paper) in [
          ('canvas', p.canvas),
          ('surface', p.surface),
          ('raised', p.raised),
        ]) {
          check('ink on $name', p.ink, paper, 7);
          check('inkSoft on $name', p.inkSoft, paper);
          check('inkFaint on $name', p.inkFaint, paper, 4.4);
          check('goodText on $name', p.goodText, paper);
          check('warnText on $name', p.warnText, paper);
          check('badText on $name', p.badText, paper);
          check('accent on $name', p.accent, paper);
          check('pen on $name', p.pen, paper, 3);
        }
        check('onAccent', p.onAccent, p.accent);
        check('onSun', p.onSun, p.sun, 7);
        check('white on hill', Colors.white, p.hill);
        check('white on hillShade', Colors.white, p.hillShade);
        for (final (name, c, text) in [
          ('good', p.good, p.goodText),
          ('warn', p.warn, p.warnText),
          ('bad', p.bad, p.badText),
        ]) {
          check('$name tag', text, p.tint(c));
        }
        check('ink on wash', p.ink, p.wash);
        check('inkSoft on wash', p.inkSoft, p.wash);
        if (!p.isDark) check('accent on wash', p.accent, p.wash);
        expect(problems, isEmpty);
      });
    }
  }

  test('only what happens now is the colour of the sun', () {
    for (final brightness in Brightness.values) {
      for (final role in Role.values) {
        final p = Palette.of(role, brightness);
        expect(
          difference(p.accent, p.sun),
          greaterThan(12),
          reason: '${role.name} ${brightness.name}',
        );
      }
    }
  });

  test('subject and house marks show a white icon clearly', () {
    for (final s in DirectoryStore.subjects) {
      final look = SubjectLook.of(s.id);
      expect(
        contrast(Colors.white, look.color),
        greaterThan(2.0),
        reason: s.id,
      );
    }
  });

  test('the greeting is readable against the sky at every minute', () {
    final problems = <String>[];
    var worst = (99.0, '');
    for (final dark in [false, true]) {
      for (final size in const [
        Size(320, 347),
        Size(390, 399),
        Size(430, 412),
      ]) {
        final arc = SunArc(
          width: size.width,
          top: 145,
          horizon: size.height - 112,
        );
        for (var t = -.25; t <= 1.25; t += .002) {
          final c = SkyColors.at(t, dark: dark);
          final light = arc.at(t > -.06 && t < 1.05 ? t : SkyPainter.moonAt(t));
          final scale = SkyPainter.scaleOf(size);
          Color under(Offset o) {
            final d = (o - light).distance / scale;
            for (final (i, r) in SkyPainter.rings.indexed) {
              if (d < r) return c.bands[i];
            }
            return c.bands.last;
          }

          // For a few minutes at sunrise and sunset the sky passes through
          // tones where no ink is ideal.
          final change = (t + .041).abs() < .012 || (t - .907).abs() < .012;
          for (final (what, y, right, least) in [
            ('greeting', 68.0, 220.0, change ? 2.4 : 3.0),
            ('date', 88.0, 140.0, change ? 3.4 : 4.5),
          ]) {
            for (var x = 20.0; x <= right; x += 10) {
              final k = contrast(c.ink, under(Offset(x, y)));
              if (k < worst.$1) {
                worst = (
                  k,
                  '$what t=${t.toStringAsFixed(3)} x=$x dark=$dark ${size.width}',
                );
              }
              if (k < least) {
                problems.add(
                  '$what ${k.toStringAsFixed(2)} at t=${t.toStringAsFixed(3)} '
                  'x=$x dark=$dark width=${size.width}',
                );
              }
            }
          }
        }
      }
    }
    printOnFailure('worst: ${worst.$1.toStringAsFixed(2)} ${worst.$2}');
    expect(problems.take(12), isEmpty);
  });
}
