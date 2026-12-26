import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/app/pages.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/homework/marked_sheet.dart';
import 'package:school_app/features/homework/photo_print.dart';
import 'package:school_app/features/homework/plane_flight.dart';
import 'package:school_app/features/homework/sheet.dart';
import 'package:school_app/features/homework/sheet_layout.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';
import '../support/photos.dart';

const _maths = 'hw-8b-math';
const _reader = Reader('a phone', Screens.phone);
const _tablet = Reader('a tablet', Screens.tablet);

SubmissionState? _state(School school, String id) =>
    school.homework.submission(id, Cast.maya)?.state;

/// What a teacher was told about one homework.
Iterable<AppAlert> _news(School school, String teacher, String id) => school
    .inbox
    .forPerson(teacher)
    .where((a) => a.link?.startsWith('marking:$id/') ?? false);

Future<void> _open(WidgetTester tester, String link) async {
  final context = tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .context;
  context.openLink(link);
  await settle(tester, 1200);
}

Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).last).pop();
  await settle(tester, 800);
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a draft is still there after leaving and coming back', (
    tester,
  ) async {
    final school = await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');
    expect(find.text('Draft saved'), findsNothing);
    await tester.enterText(find.byType(TextField), 'There are 24 boys.');
    await settle(tester, 400);
    expect(find.text('Draft saved'), findsOneWidget);
    expect(_state(school, _maths), SubmissionState.draft);

    await _back(tester);
    expect(find.text('Draft saved'), findsNothing);
    await _open(tester, 'homework:$_maths');
    expect(find.text('There are 24 boys.'), findsOneWidget);
    expect(find.text('Draft saved'), findsOneWidget);
  });

  testWidgets('the line being written stays above the keyboard', (
    tester,
  ) async {
    await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');
    final page = find.byType(TextField);
    await tester.tap(page);
    const keyboard = 336.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    await settle(tester, 900);
    await tester.enterText(
      page,
      [for (var i = 1; i <= 11; i++) '$i. It is ${i * 4} to ${i * 6}.']
          .join('\n'),
    );
    await settle(tester, 900);
    final button = tester.getRect(find.text('Hand in'));
    expect(button.bottom, lessThan(Screens.phone.height - keyboard));
    final caret = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    final line = caret.localToGlobal(
      caret.getLocalRectForCaret(caret.selection!.extent).bottomLeft,
    );
    expect(line.dy, lessThan(button.top));
    await shot(tester, 'writing-typing');
  });

  for (final reader in const [
    Reader('a phone', Screens.phone),
    Reader('a small phone, large text', Screens.small, textScale: 1.3),
  ]) {
    testWidgets('words stay on the ruled lines of a long page: '
        '${reader.name}', (tester) async {
      final school = await openApp(tester, Role.student, reader);
      final text = [for (var i = 1; i <= 30; i++) 'Step $i.'].join('\n');
      final page = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is SheetPainter,
      );
      final rules = <double>[];
      void readRules() {
        rules.clear();
        expect(
          page,
          paints..everything((method, arguments) {
            if (method == #drawLine) {
              final from = arguments.first as Offset;
              if (from.dx == 0) rules.add(from.dy);
            }
            return true;
          }),
        );
      }

      await _open(tester, 'homework:hw-8b-math');
      await tester.enterText(find.byType(TextField), text);
      await settle(tester, 400);
      readRules();
      final unit = tester.getSize(page).width / SheetLayout.width;
      final writing = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      double lineAt(int step) => writing
          .getLocalRectForCaret(
            TextPosition(offset: text.indexOf('Step $step.')),
          )
          .bottom;
      expect(
        (rules[29] - rules[0]) * unit,
        moreOrLessEquals(lineAt(30) - lineAt(1), epsilon: .6),
      );

      // On the page everyone reads they keep to the lines as well.
      school.homework
        ..submit('hw-8b-math', Cast.maya, text: text)
        ..returnWork('hw-8b-math', Cast.maya, score: 9);
      await settle(tester, 600);
      readRules();
      final words = (tester.widget<CustomPaint>(page).painter! as SheetPainter)
          .layout!
          .words
          .computeLineMetrics();
      expect(
        rules[29] - rules[0],
        moreOrLessEquals(words[29].baseline - words[0].baseline, epsilon: .6),
      );
    });
  }

  testWidgets('handing in folds the page up, sends it once and says so', (
    tester,
  ) async {
    final school = await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');
    await tester.enterText(
      find.byType(TextField),
      'The ratio of boys to girls is 3 to 4.\nThere are 24 boys, so there '
      'are 32 girls.\nThat makes 56 students in all.',
    );
    await settle(tester, 400);
    await tester.tap(find.text('Hand in'));
    // Again, before the page has had time to change.
    await tester.tap(find.text('Hand in'));
    expect(_state(school, _maths), SubmissionState.submitted);
    await tester.pump();
    await tester.pump();
    expect(find.byType(PlaneFlight), findsOneWidget);
    const frames = 18;
    final step = PlaneFlight.duration ~/ frames;
    for (var i = 0; i < frames; i++) {
      await shot(tester, 'plane-${'$i'.padLeft(2, '0')}');
      await tester.tapAt(tester.getCenter(find.byType(PlaneFlight)));
      await tester.pump(step);
    }
    await settle(tester, 800);
    await shot(tester, 'plane-end');
    expect(find.byType(PlaneFlight), findsNothing);
    expect(find.text('Handed in to Mr Petrov'), findsOneWidget);
    expect(find.text('You will see the marks here.'), findsOneWidget);
    expect(find.text('Hand in'), findsNothing);
    expect(_news(school, Cast.petrov, _maths), hasLength(1));
    expect(tester.takeException(), isNull);

    // It can be read again, but not changed.
    await tester.tap(find.text('Read what was handed in'));
    await settle(tester, 600);
    expect(find.byType(TextField), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('Maya Fernandes wrote: The ratio')),
      findsOneWidget,
    );

    // And it has moved in the list.
    await _back(tester);
    expect(
      school.homework.openFor(Cast.maya).map((h) => h.id),
      isNot(contains(_maths)),
    );
  });

  testWidgets('the paper keeps its sides until its corners are down', (
    tester,
  ) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(const Color(0xFFFFFFFF), BlendMode.src);
    final page = recorder.endRecording().toImageSync(300, 396);
    final run = AnimationController(vsync: tester);
    addTearDown(run.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Role.student, Brightness.light),
        home: PlaneFlight(
          animation: run,
          page: page,
          from: const Rect.fromLTWH(45, 90, 300, 396),
          window: const Rect.fromLTWH(0, 80, 390, 600),
        ),
      ),
    );
    // Closer together than any screen draws it.
    for (var i = 0; i <= 400; i++) {
      run.value = i / 400;
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'at ${run.value}');
    }
  });

  testWidgets('on a tablet the paper that folds is no wider than the page', (
    tester,
  ) async {
    await openApp(tester, Role.student, _tablet);
    await _open(tester, 'homework:$_maths');
    await tester.enterText(find.byType(TextField), 'There are 24 boys.');
    await settle(tester, 400);
    final head = tester.getRect(find.byType(SheetHead));
    await tester.tap(find.text('Hand in'));
    await tester.pump();
    await tester.pump();
    final flight = tester.widget<PlaneFlight>(find.byType(PlaneFlight));
    expect(flight.from.topLeft, head.topLeft);
    expect(flight.from.width, head.width);
    for (var i = 0; i < 10; i++) {
      await shot(tester, 'tablet-plane-0$i');
      await tester.pump(PlaneFlight.duration ~/ 10);
    }
    await settle(tester, 800);
    expect(find.text('Handed in to Mr Petrov'), findsOneWidget);
  });

  testWidgets('with motion off it goes straight to handed in', (tester) async {
    final school = await openApp(
      tester,
      Role.student,
      const Reader('calm', Screens.phone, calm: true),
    );
    await _open(tester, 'homework:$_maths');
    await tester.enterText(find.byType(TextField), 'Twelve.');
    await tester.pump();
    await tester.tap(find.text('Hand in'));
    await tester.pump();
    expect(find.byType(PlaneFlight), findsNothing);
    expect(find.text('Handed in to Mr Petrov'), findsOneWidget);
    expect(_state(school, _maths), SubmissionState.submitted);
  });

  testWidgets('an empty page is refused until there is something on it', (
    tester,
  ) async {
    final school = await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');
    await tester.enterText(find.byType(TextField), '  \n ');
    await tester.tap(find.text('Hand in'));
    await settle(tester, 700);
    const refusal = 'Your page is empty. Write something or add a photo first.';
    expect(find.text(refusal), findsOneWidget);
    await shot(tester, 'refused-empty');
    expect(_state(school, _maths), SubmissionState.draft);
    expect(_news(school, Cast.petrov, _maths), isEmpty);

    await tester.enterText(find.byType(TextField), 'Twelve.');
    await settle(tester, 400);
    expect(find.text(refusal), findsNothing);
  });

  testWidgets('a photo is enough to hand in, and can be taken off again', (
    tester,
  ) async {
    final file = await photoOfWork(tester);
    answerPictures((_) => file.path);
    final school = await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');

    // The button ends this sentence, so the two come and go together.
    const invitation = 'Write your work here, or';
    expect(find.text(invitation), findsOneWidget);

    await addPhoto(tester);
    expect(find.byType(PhotoPrint), findsOneWidget);
    expect(find.text('Add a photo'), findsNothing);
    expect(find.text(invitation), findsNothing);
    expect(find.text('Write more here if you like'), findsOneWidget);
    await shot(tester, 'photo-on-page');
    expect(school.homework.submission(_maths, Cast.maya)!.photo, isNotNull);

    await tester.tap(roundButton('Remove the photo'));
    await settle(tester, 500);
    expect(find.byType(PhotoPrint), findsNothing);
    expect(find.text(invitation), findsOneWidget);
    expect(find.text('Add a photo'), findsOneWidget);
    expect(school.homework.submission(_maths, Cast.maya)!.photo, isNull);

    await addPhoto(tester);
    await tester.tap(find.text('Hand in'));
    await settle(tester, 3000);
    final work = school.homework.submission(_maths, Cast.maya)!;
    expect(work.state, SubmissionState.submitted);
    expect(work.photo, isNotNull);
    expect(find.text('Handed in to Mr Petrov'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a photo is not lost when the phone closes the app for it', (
    tester,
  ) async {
    final file = await photoOfWork(tester);
    var asked = 0;
    answerPictures((call) {
      if (call.method != 'retrieve') return null;
      asked++;
      return {'type': 'image', 'path': file.path};
    });
    // The app starts again. What it had saved is all it knows.
    final before = demoSchool()..homework.awaitPhoto(_maths, Cast.maya);
    final saved = before.homework.toJson();
    final school = await openApp(tester, Role.student, _reader);
    school.homework.restore(saved);

    // Another page does not take it.
    await _open(tester, 'homework:hw-8b-lab');
    await untilRead(tester);
    expect(asked, 0);
    await tester.tap(roundButton('Back'));
    await settle(tester, 700);

    await _open(tester, 'homework:$_maths');
    await untilRead(tester);
    expect(find.byType(PhotoPrint), findsOneWidget);
    expect(school.homework.submission(_maths, Cast.maya)!.photo, isNotNull);
    expect(school.homework.awaitsPhoto(_maths, Cast.maya), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a camera that is switched off says what to do', (tester) async {
    answerPictures(
      (_) => throw PlatformException(code: 'camera_access_denied'),
    );
    await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework:$_maths');
    await tester.ensureVisible(find.text('Add a photo'));
    await tester.pump();
    await tester.tap(find.text('Add a photo'));
    await settle(tester, 600);
    await tester.tap(find.text('Take a photo'));
    await settle(tester, 900);
    expect(
      find.textContaining('The camera is switched off for Sundial'),
      findsOneWidget,
    );
    await shot(tester, 'camera-refused');
    expect(find.byType(PhotoPrint), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('late work says so and can still be handed in', (tester) async {
    useScreen(tester, Screens.phone);
    final (school, wait) = tickingSchool();
    await pumpPage(tester, school, appPages.build(Feature.homework, _maths));
    await settle(tester);
    const late = 'This is overdue. You can still hand it in.';
    expect(find.text(late), findsNothing);
    // It turns five while the page is open.
    wait(const Duration(hours: 7));
    school.clock.notifyListeners();
    await settle(tester, 600);
    expect(find.text(late), findsOneWidget);
    await shot(tester, 'overdue');
    await tester.enterText(find.byType(TextField), 'Sorry, here it is.');
    await tester.pump();
    await tester.tap(find.text('Hand in'));
    await settle(tester, 3000);
    expect(_state(school, _maths), SubmissionState.submitted);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the three lists hold what they say', (tester) async {
    await openApp(tester, Role.student, _reader);
    await _open(tester, 'homework');
    expect(find.text('Ratio word problems'), findsOneWidget);
    expect(find.text('Mi fin de semana'), findsNothing);

    await tester.tap(find.text('Handed in'));
    await tester.pump(const Duration(milliseconds: 120));
    await shot(tester, 'list-sliding');
    await settle(tester, 700);
    expect(find.text('Mi fin de semana'), findsOneWidget);
    expect(find.text('Ratio word problems'), findsNothing);
    await shot(tester, 'list-handed-in');

    await tester.tap(find.text('Marked'));
    await settle(tester, 700);
    expect(find.text('Food web of a rock pool'), findsOneWidget);
    expect(find.text('18/20'), findsOneWidget);
    await shot(tester, 'list-marked');
    await tester.tap(find.text('Food web of a rock pool'));
    await settle(tester, 1200);
    expect(
      find.bySemanticsLabel(RegExp('Marked 18 out of 20')),
      findsOneWidget,
    );
  });

  testWidgets('a small phone follows the red pen until someone scrolls', (
    tester,
  ) async {
    await openApp(
      tester,
      Role.student,
      const Reader('a small phone', Screens.small),
    );
    await _open(tester, 'homework:hw-8b-web');
    ScrollPosition page() =>
        Scrollable.of(tester.element(find.byType(MarkedSheet))).position;
    final score = find.bySemanticsLabel(RegExp('Marked 18 out of 20'));
    expect(page().pixels, 0);
    expect(tester.getRect(score).top, greaterThan(Screens.small.height));

    // By the end the score, the comment and the button are all in view.
    await settle(tester, 8000);
    expect(tester.getRect(score).top, greaterThan(100));
    expect(
      tester.getRect(find.text('Play again')).bottom,
      lessThan(Screens.small.height),
    );
    await shot(tester, 'follow-end');

    // Once more, from the top. This time someone wants to read.
    final end = page().pixels;
    await tester.tap(find.text('Play again'));
    await settle(tester, 1500);
    expect(page().pixels, lessThan(end - 100));
    await tester.drag(find.byType(MarkedSheet), const Offset(0, -60));
    await settle(tester, 800);
    final chosen = page().pixels;
    await settle(tester, 7000);
    expect(find.text('Play again'), findsOneWidget);
    expect(page().pixels, chosen);
  });

  testWidgets('a parent reads both children’s work but cannot hand it in', (
    tester,
  ) async {
    final school = await openApp(tester, Role.parent, _reader);
    await _open(tester, 'homework');
    expect(find.text('Ratio word problems'), findsOneWidget);
    await tester.tap(find.text('Leo'));
    await settle(tester, 900);
    expect(find.text('Ratio word problems'), findsNothing);
    expect(school.session.focusStudent.id, Cast.leo);

    await _open(tester, 'homework:$_maths');
    expect(find.text('Maya has not started this.'), findsOneWidget);
    expect(find.text('Hand in'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await _back(tester);

    // Started, but what it says so far is Maya's business.
    await _open(tester, 'homework:hw-8b-lab');
    expect(find.textContaining('Maya has started this'), findsOneWidget);
    expect(find.textContaining('pondweed make more'), findsNothing);
  });
}
