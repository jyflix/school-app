import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/homework/plane_flight.dart';
import 'package:school_app/features/homework/score_ruler.dart';
import 'package:school_app/features/homework/sheet.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';
import '../support/photos.dart';

const _maths = 'hw-8b-math';
const _reader = Reader('a phone', Screens.phone);
const _calm = Reader('motion off', Screens.phone, calm: true);

/// A page of an exercise book, held upright.
const _upright = Size(700, 1000);

Future<void> _open(WidgetTester tester, String link) async {
  final context = tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .context;
  context.openLink(link);
  await settle(tester, 1200);
}

Future<void> _show(WidgetTester tester, Finder what, [double at = .5]) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: at);
  await tester.pump();
}

final _closer = roundButton('Look closer at the photo');

/// The photo on the page in front.
Finder get _picture => find.descendant(
  of: topPage,
  matching: find.bySemanticsLabel('Photo of the work'),
);

/// Maya hands in her maths as a photo.
Future<School> _photoHandedIn(WidgetTester tester, Reader reader) async {
  final file = await photoOfWork(tester, size: _upright);
  answerPictures((_) => file.path);
  final school = await openApp(tester, Role.student, reader);
  await _open(tester, 'homework:$_maths');
  await addPhoto(tester);
  await tester.tap(find.text('Hand in'));
  await settle(tester, 3000);
  return school;
}

Future<void> _signIn(WidgetTester tester, School school, String who) async {
  school.session.signInAs(who);
  await settle(tester, 1500);
}

/// The part of the photo with red pen on it, as shares of the photo.
Future<Rect> _redPen(WidgetTester tester) async {
  final photo = tester.getRect(_picture);
  final pen = tester.element(_picture).colors.pen;
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final pixels = (await tester.runAsync(() async {
    final image = await layer.toImage(photo);
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!;
  }))!;
  final width = photo.width.ceil();
  Rect? ink;
  for (var i = 0; i < pixels.lengthInBytes; i += 4) {
    final off =
        (pixels.getUint8(i) - pen.r * 255).abs() +
        (pixels.getUint8(i + 1) - pen.g * 255).abs() +
        (pixels.getUint8(i + 2) - pen.b * 255).abs();
    if (off > 30) continue;
    final x = i ~/ 4 % width, y = i ~/ 4 ~/ width;
    final dot = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
    ink = ink?.expandToInclude(dot) ?? dot;
  }
  expect(ink, isNotNull, reason: 'there is red pen on the photo');
  return Rect.fromLTRB(
    ink!.left / photo.width,
    ink.top / photo.height,
    ink.right / photo.width,
    ink.bottom / photo.height,
  );
}

void _expectSame(Rect a, Rect b) {
  for (final (x, y) in [
    (a.left, b.left),
    (a.top, b.top),
    (a.right, b.right),
    (a.bottom, b.bottom),
  ]) {
    expect(x, closeTo(y, .015));
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a photo is as wide as the writing, at its own height', (
    tester,
  ) async {
    final file = await photoOfWork(tester, size: _upright);
    answerPictures((_) => file.path);
    final school = await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');
    await addPhoto(tester);

    void expectLarge(String where) {
      final photo = tester.getSize(_picture);
      expect(photo.width, greaterThan(285), reason: where);
      expect(photo.aspectRatio, closeTo(.7, .01), reason: where);
    }

    expectLarge('while writing');
    await shot(tester, 'photo-writing');
    await tester.tap(find.text('Hand in'));
    await settle(tester, 3000);
    await tester.tap(find.text('Read what was handed in'));
    await settle(tester, 700);
    expectLarge('in the copy');
    await _signIn(tester, school, Cast.petrov);
    await _open(tester, 'marking:$_maths/${Cast.maya}');
    expectLarge('under the red pen');
    await shot(tester, 'photo-marking');
    expect(tester.takeException(), isNull);
  });

  testWidgets('looking closely at a photo puts no mark on it', (tester) async {
    final school = await _photoHandedIn(tester, _reader);
    await _signIn(tester, school, Cast.petrov);
    await _open(tester, 'marking:$_maths/${Cast.maya}');
    for (final tool in ['Tick stamp', 'Red pen']) {
      await tester.tap(
        find.byWidgetPredicate((w) => w is Pressable && w.label == tool),
      );
      await settle(tester, 300);
      await _show(tester, _closer, .6);
      await tester.tap(_closer);
      await settle(tester, 900);
      expect(find.text('Maya Fernandes'), findsWidgets);
      final before = tester.getSize(_picture);
      await tester.tap(roundButton('Zoom in'));
      await settle(tester, 500);
      expect(tester.getRect(_picture).width, greaterThan(before.width * 1.4));
      await shot(tester, 'photo-close-$tool');
      await tester.tap(roundButton('Close'));
      await settle(tester, 900);
      expect(
        tester.widget<PenPad>(find.byType(PenPad)).strokes,
        isEmpty,
        reason: tool,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the red pen lies on the same words when a photo is large', (
    tester,
  ) async {
    final school = await _photoHandedIn(tester, _calm);
    await _signIn(tester, school, Cast.petrov);
    await _open(tester, 'marking:$_maths/${Cast.maya}');
    await tester.tapAt(
      tester.getRect(_picture).topLeft + const Offset(150, 120),
    );
    await settle(tester, 700);
    final marked = await _redPen(tester);
    expect(marked.width, lessThan(.2));
    await _show(tester, _closer, .6);
    await tester.tap(_closer);
    await settle(tester, 900);
    _expectSame(await _redPen(tester), marked);
    await shot(tester, 'photo-close-marks');
    await tester.tap(roundButton('Close'));
    await settle(tester, 900);
    await tester.tap(find.byType(ScoreRuler));
    await settle(tester, 500);
    await tester.tap(find.text('Return to Maya'));
    await settle(tester, 900);

    for (final who in [Cast.maya, Cast.anita]) {
      await _signIn(tester, school, who);
      await _open(tester, 'homework:$_maths');
      await settle(tester, 500);
      await _show(tester, _closer, .6);
      _expectSame(await _redPen(tester), marked);
      await tester.tap(_closer);
      await settle(tester, 900);
      _expectSame(await _redPen(tester), marked);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('marks on an older photo stay on the words they were put on', (
    tester,
  ) async {
    final school = await _photoHandedIn(tester, _calm);
    // As it was kept before photos were kept with their shape.
    final saved = school.homework.toJson();
    for (final s in (saved['submissions']! as List).cast<Json>()) {
      s.remove('photoShape');
    }
    school.homework.restore(saved);
    await tester.tap(find.text('Read what was handed in'));
    await untilRead(tester);
    final sheet = tester.getRect(find.byType(SheetPage));
    final unit = sheet.width / 360;
    final photo = tester.getRect(_picture);
    expect(photo.height, closeTo(242 * unit, 3));
    expect(photo.center.dx, closeTo(sheet.left + (34 + 146) * unit, 1));
    await _show(tester, _closer);
    await tester.tap(_closer);
    await untilRead(tester);
    expect(tester.getSize(_picture).aspectRatio, closeTo(.7, .01));
  });

  testWidgets('nothing but the paper is folded', (tester) async {
    final file = await photoOfWork(tester, size: _upright);
    answerPictures((_) => file.path);
    await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');
    await addPhoto(tester);
    expect(roundButton('Remove the photo'), findsOneWidget);
    expect(_closer, findsOneWidget);
    await tester.tap(find.text('Hand in'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(PlaneFlight), findsOneWidget);
    expect(roundButton('Remove the photo'), findsNothing);
    expect(_closer, findsNothing);
    await settle(tester, 2500);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page that is being folded takes no more touches', (
    tester,
  ) async {
    await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');
    await tester.enterText(find.byType(TextField), 'There are 24 boys.');
    await settle(tester, 400);
    final under = tester.getRect(find.text('Add a photo')).center;
    await tester.tap(find.text('Hand in'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(PlaneFlight), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(Offset(200, 330 + 40.0 * i));
      await tester.tapAt(under);
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.testTextInput.isVisible, isFalse);
    }
    await settle(tester, 2500);
    expect(find.text('Handed in to Mr Petrov'), findsOneWidget);
    expect(find.text('Choose from your photos'), findsNothing);
  });
}
