import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/transport/map/map_layout.dart';
import 'package:school_app/features/transport/map/place_labels.dart';
import 'package:school_app/features/transport/map/route_shape.dart';

import '../support/harness.dart';

/// The map: the road, and the names on it.
void main() {
  setUpAll(loadAppFonts);

  group('the road', () {
    for (final id in ['north', 'east', 'harbour']) {
      test('$id passes through every stop and never kinks', () {
        final stops = demoSchool().transport.route(id).stops;
        final road = RouteShape.through(stops);
        for (final (i, s) in stops.indexed) {
          final there = road.at(road.distanceAt(i.toDouble()));
          expect((there - placeOf(s)).distance, lessThan(.5));
        }
        // A bus a little further on faces almost the same way, sharp turns and
        // both ends included.
        var last = road.headingAt(0);
        for (var d = 0.0; d <= road.length; d += 4) {
          final now = road.headingAt(d);
          final turn = (now - last + math.pi) % (2 * math.pi) - math.pi;
          expect(turn.abs(), lessThan(.12), reason: 'at $d of ${road.length}');
          last = now;
        }
      });
    }

    test('can halt short of the school', () {
      final road = RouteShape.through(
        demoSchool().transport.routes.first.stops,
      );
      const short = (start: 0.0, end: 60.0);
      expect(road.distanceAt(5, short: short), road.length - 60);
      expect(road.distanceAt(4, short: short), road.stopsAt[4]);
      expect(road.distanceAt(99, short: short), road.length - 60);
      expect(road.distanceAt(-1), 0);
    });
  });

  group('names', () {
    /// Checks one map: every name is there, clear of the road and the others.
    void check(MapLayout map, Size size, {required bool follow}) {
      expect(map.names, isNotEmpty);
      final boxes = [for (final l in map.places) l.box];
      final corner = map.zoom.place(map.focus) - size.center(Offset.zero);
      for (final (i, box) in boxes.indexed) {
        for (final other in boxes.skip(i + 1)) {
          expect(box.overlaps(other), isFalse);
        }
        for (final m in map.markers) {
          expect(distanceTo(box, m), greaterThan(map.zoom.stop));
        }
        for (final s in map.shapes) {
          for (final p in s.points) {
            expect(
              distanceTo(box, map.zoom.place(p)),
              greaterThan(map.zoom.kerb / 2),
            );
          }
        }
        if (follow) continue;
        final on = box.shift(-corner);
        expect(on.left >= 0 && on.top >= 0, isTrue);
        expect(on.right <= size.width && on.bottom <= size.height, isTrue);
        // The button at the top right hides none of them.
        expect(on.overlaps(_button(size)), isFalse);
      }
      if (follow) return;
      // Nor does the line about the position cover a stop or the school.
      for (final m in map.markers) {
        final at = m - corner;
        final covered = at.dx < 128 && at.dy > size.height - 28;
        expect(covered, isFalse, reason: '$at in $size');
      }
    }

    const sizes = [
      Size(280, 220),
      Size(288, 250),
      Size(350, 280),
      Size(390, 330),
      Size(786, 420),
    ];
    for (final size in sizes) {
      testWidgets('fit a map ${size.width} wide', (tester) async {
        final school = demoSchool();
        await pumpPage(tester, school, const SizedBox());
        final context = tester.element(find.byType(SizedBox).last);
        final day = DateTime(2026, 3, 17);
        final maya = school.directory.student(Cast.maya);
        MapLayout lay(
          List<Trip> trips, {
          bool follow = false,
          Map<String, Person> homes = const {},
          double text = 1,
        }) => MapLayout.of(
          context,
          size: size,
          insets: EdgeInsets.zero,
          trips: trips,
          follow: follow,
          homes: homes,
          corner: _button(size).size,
          scaler: TextScaler.linear(text),
        );

        for (final text in [1.0, 1.35]) {
          for (final r in school.transport.routes) {
            for (final run in TripRun.values) {
              final trip = Trip(routeId: r.id, date: day, run: run);
              for (final follow in [false, true]) {
                final map = lay([trip], follow: follow, text: text);
                expect(map.names, hasLength(r.stops.length));
                check(map, size, follow: follow);
                map.dispose();
              }
              for (final s in r.stops.take(r.stops.length - 1)) {
                final map = lay([trip], homes: {s.id: maya}, text: text);
                expect(map.names, hasLength(r.stops.length));
                check(map, size, follow: false);
                map.dispose();
              }
            }
          }
          final all = lay([
            for (final r in school.transport.routes)
              Trip(routeId: r.id, date: day, run: .morning),
          ], text: text);
          expect(all.names, hasLength(4));
          check(all, size, follow: false);
          all.dispose();
        }
      });
    }
  });
}

/// Where a page puts the button that follows the bus.
Rect _button(Size map) => Rect.fromLTWH(map.width - 62, 0, 62, 62);
