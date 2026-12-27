import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  final directory = demoSchool().directory;
  final known = [
    for (final id in Cast.demoFor.values) directory.person(id),
    directory.person(Cast.leo),
  ];

  Future<void> show(WidgetTester tester, Person person, double size) =>
      tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Role.student, Brightness.light),
          home: Center(
            child: RepaintBoundary(child: Avatar(person, size: size)),
          ),
        ),
      );

  testWidgets('those you meet on the first screen have a face', (tester) async {
    final faces = <String, Uint8List>{};
    for (final person in known) {
      for (final size in [132.0, 24.0, 44.0]) {
        await show(tester, person, size);
        expect(tester.takeException(), isNull, reason: person.name);
        expect(find.byType(Text), findsNothing, reason: person.name);
      }
      final picture = tester.renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.byType(Avatar),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      final bytes = await tester.runAsync(() async {
        final image = await picture.toImage();
        final data = await image.toByteData();
        image.dispose();
        return data!.buffer.asUint8List();
      });
      for (final MapEntry(:key, :value) in faces.entries) {
        expect(
          listEquals(value, bytes),
          isFalse,
          reason: '$key, ${person.name}',
        );
      }
      faces[person.name] = bytes!;
    }
  });

  testWidgets('everybody else has their initials', (tester) async {
    final others = [
      directory.students.firstWhere((p) => !known.contains(p)),
      directory.person(Cast.petrov),
      directory.person(Cast.siddiqui),
    ];
    for (final person in others) {
      await show(tester, person, 44);
      expect(find.text(person.initials), findsOne);
    }
  });
}
