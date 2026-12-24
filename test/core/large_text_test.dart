import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> show(WidgetTester tester, Widget child, double textScale) async {
    useScreen(tester, Screens.small);
    await pumpPage(
      tester,
      demoSchool(),
      Scaffold(body: Center(child: child)),
      role: Role.student,
      textScale: textScale,
    );
    await settle(tester);
  }

  testWidgets('a tag moves under the title when text is large', (tester) async {
    const row = RowTile(
      title: 'Photosynthesis lab write-up',
      subtitle: 'About 35 min',
      trailing: Tag('Tomorrow'),
    );
    await show(tester, row, 1);
    expect(
      tester.getTopLeft(find.text('Tomorrow')).dx,
      greaterThan(
        tester.getTopRight(find.text('Photosynthesis lab write-up')).dx,
      ),
    );

    await show(tester, row, 1.6);
    expect(
      tester.getTopLeft(find.text('Tomorrow')).dy,
      greaterThan(tester.getBottomLeft(find.text('About 35 min')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a small trailing piece stays beside the title', (tester) async {
    const row = RowTile(
      title: 'Alerts',
      trailing: Icon(Icons.check, key: Key('end')),
    );
    await show(tester, row, 1.6);
    expect(
      tester.getTopLeft(find.byKey(const Key('end'))).dx,
      greaterThan(tester.getTopRight(find.text('Alerts')).dx),
    );
  });

  testWidgets('one line of text shrinks to fit before it is cut', (
    tester,
  ) async {
    double sizeOf(String text) =>
        tester.widget<Text>(find.text(text)).style!.fontSize!;
    Widget line(String text, double width) => SizedBox(
      width: width,
      child: FitText(text, style: const TextStyle(fontSize: 30)),
    );

    await show(tester, line('Maths', 260), 1);
    expect(sizeOf('Maths'), 30);

    await show(tester, line('Good morning, Maya', 230), 1);
    expect(sizeOf('Good morning, Maya'), inExclusiveRange(21, 30));

    await show(tester, line('Good morning, Maximiliana', 120), 1);
    expect(sizeOf('Good morning, Maximiliana'), closeTo(21, .01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long word in a title shrinks and is never split', (
    tester,
  ) async {
    useScreen(tester, Screens.small);
    await pumpPage(
      tester,
      demoSchool(),
      const PageFrame(title: 'Notifications', children: [Text('Hello')]),
      role: Role.student,
      textScale: 1.6,
    );
    await settle(tester);
    final title = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.text('Notifications').first,
        matching: find.byType(RichText),
      ),
    );
    expect(
      title.size.height,
      lessThan(title.text.style!.fontSize! * 1.6 * 1.6),
      reason: 'one line, not two',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long fact goes under its label, a short one beside it', (
    tester,
  ) async {
    await show(
      tester,
      const Facts([
        ('Shelf', 'C2'),
        ('The school', 'Made up. Larkfield and everyone in it are invented.'),
      ]),
      1,
    );
    expect(
      tester.getCenter(find.text('C2')).dy,
      closeTo(tester.getCenter(find.text('Shelf')).dy, 3),
    );
    expect(tester.getTopRight(find.text('C2')).dx, closeTo(320, 1));
    expect(
      tester.getTopLeft(find.textContaining('Made up')).dy,
      greaterThan(tester.getBottomLeft(find.text('The school')).dy),
    );
  });
}
