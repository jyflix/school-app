import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/shell.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/account/crowd.dart';
import 'package:school_app/features/account/welcome.dart';
import 'package:school_app/features/account/welcome_fit.dart';
import 'package:school_app/features/account/welcome_ground.dart';

import '../support/harness.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<School> open(
    WidgetTester tester, {
    Size size = Screens.phone,
    double top = 47,
    double bottom = 34,
    double text = 1,
    bool bold = false,
    bool calm = false,
    void Function(School school)? before,
  }) async {
    useScreen(tester, size, top: top, bottom: bottom);
    tester.platformDispatcher
      ..textScaleFactorTestValue = text
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: calm,
        boldText: bold,
      );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final school = demoSchool();
    before?.call(school);
    await tester.pumpWidget(SundialApp(school: school));
    await settle(tester, calm ? 100 : 3600);
    expect(tester.takeException(), isNull);
    expect(find.byType(WelcomePage), findsOneWidget);
    return school;
  }

  Crowd crowd(WidgetTester tester) => tester.widget(find.byType(Crowd));
  WelcomeFit fit(WidgetTester tester) =>
      tester.widget<WelcomeGround>(find.byType(WelcomeGround)).fit;
  Role? picked(WidgetTester tester) => switch (crowd(tester)) {
    Crowd(:final roles, picked: final i?) => roles[i],
    _ => null,
  };

  /// The words of the button, once [role] is picked.
  Finder go(WidgetTester tester, Role role) => find.text(
    fit(tester).shortGo ? WelcomeWords.go : WelcomeWords.goAs(role),
  );

  Rect wordsOf(WidgetTester tester, Finder words) => tester.getRect(
    find.descendant(of: words, matching: find.byType(RichText)),
  );

  /// Fails if some of [words] is on a line that there is no room for.
  void expectWhole(WidgetTester tester, Finder words) {
    final it = tester.renderObject<RenderParagraph>(
      find.descendant(of: words, matching: find.byType(RichText)),
    );
    final painter = TextPainter(
      text: it.text,
      textScaler: it.textScaler,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: it.size.width + .1);
    expect(
      painter.height,
      lessThanOrEqualTo(it.size.height + .1),
      reason: '"${it.text.toPlainText()}" is cut off',
    );
    painter.dispose();
  }

  /// How much of [words] there is to see.
  double shown(WidgetTester tester, Finder words) => tester
      .widgetList<FadeTransition>(
        find.ancestor(of: words, matching: find.byType(FadeTransition)),
      )
      .fold(1, (shown, fade) => shown * fade.opacity.value);

  /// The name of the app and the question are there, or they are gone. They are
  /// never cut in half by the edge of the screen, which starts at [top].
  void expectNoneCut(WidgetTester tester, double top) {
    for (final word in ['S', 'Who']) {
      final cut = tester.getRect(find.text(word)).top < top;
      expect(shown(tester, find.text(word)), cut ? 0 : 1, reason: word);
    }
  }

  /// All that can be tapped for a role.
  Rect place(WidgetTester tester, Role role) => tester.getRect(
    find.ancestor(of: find.text(role.label), matching: find.byType(Pressable)),
  );

  for (final (size, top, bottom, text, bold) in [
    (const Size(320, 568), 20.0, 0.0, 1.0, false),
    (const Size(344, 882), 30.0, 24.0, 1.0, false),
    (const Size(360, 640), 24.0, 0.0, 1.0, false),
    (const Size(375, 667), 20.0, 0.0, 1.0, false),
    (const Size(360, 800), 32.0, 24.0, 1.0, false),
    (const Size(360, 800), 32.0, 24.0, 1.3, false),
    (const Size(412, 915), 32.0, 48.0, 1.15, false),
    (const Size(390, 844), 47.0, 34.0, 1.0, false),
    (const Size(393, 852), 59.0, 34.0, 1.5, false),
    (const Size(430, 932), 59.0, 34.0, 2.0, false),
    (const Size(673, 841), 32.0, 24.0, 1.0, false),
    (const Size(844, 390), 0.0, 21.0, 1.0, false),
    (Screens.tablet, 24.0, 20.0, 1.0, false),
    (Screens.tablet, 24.0, 20.0, 2.0, false),
    (const Size(1280, 800), 24.0, 20.0, 1.0, false),
    (const Size(320, 568), 20.0, 0.0, 1.0, true),
    (const Size(360, 640), 24.0, 0.0, 1.0, true),
    (const Size(360, 800), 32.0, 24.0, 1.0, true),
    (const Size(390, 844), 47.0, 34.0, 1.3, true),
    (const Size(430, 932), 59.0, 34.0, 1.0, true),
    (const Size(844, 390), 0.0, 21.0, 1.0, true),
  ]) {
    testWidgets('asks who you are, with everybody in sight, on '
        '${size.width.round()} by ${size.height.round()} at text size $text'
        '${bold ? ' in bold' : ''}', (tester) async {
      await open(
        tester,
        size: size,
        top: top,
        bottom: bottom,
        text: text,
        bold: bold,
      );
      final f = fit(tester);
      final screen = Offset.zero & size;
      expect(f.scrolls, isFalse);
      // It is asked in full, on one line.
      final question = [
        for (final word in ['Who', ' are', ' you?'])
          wordsOf(tester, find.text(word)),
      ];
      expect(question.first.left, greaterThanOrEqualTo(16));
      expect(question.last.right, lessThanOrEqualTo(size.width - 16));
      expect(question.first.top, greaterThanOrEqualTo(top));
      expect(shown(tester, find.text('S')), 1);
      expect(shown(tester, find.text('Who')), 1);

      void allClear(Rect ground) {
        final names = {
          for (final role in Role.values)
            role: wordsOf(tester, find.text(role.label)),
        };
        for (final MapEntry(key: role, value: at) in names.entries) {
          expect(find.text(role.label).hitTestable(), findsOneWidget);
          expect(at.intersect(screen), at, reason: '${role.label} is cut off');
          expect(at.top, greaterThan(question.first.bottom));
          expect(at.bottom, lessThan(ground.top), reason: role.label);
          final button = place(tester, role);
          expect(button.shortestSide, greaterThanOrEqualTo(44));
          for (final MapEntry(key: other, value: there) in names.entries) {
            if (other == role) continue;
            expect(
              at.inflate(3).overlaps(there),
              isFalse,
              reason: '${role.label} is too close to ${other.label}',
            );
            expect(
              button.deflate(.1).overlaps(place(tester, other)),
              isFalse,
              reason: '${role.label} takes the taps of ${other.label}',
            );
          }
        }
      }

      final note = wordsOf(tester, find.text(WelcomeWords.note));
      expect(note.intersect(screen), note);
      final hint = wordsOf(tester, find.text(f.hintWords));
      expect(hint.bottom, lessThanOrEqualTo(note.top));
      expectWhole(tester, find.text(WelcomeWords.note));
      expectWhole(tester, find.text(f.hintWords));
      allClear(hint);
      for (final role in Role.values) {
        await tester.tap(find.text(role.label));
        await settle(tester, 900);
        expect(tester.takeException(), isNull);
        expect(picked(tester), role);
        expect(find.text(f.hintWords), findsNothing);
        final words = wordsOf(tester, go(tester, role));
        expect(go(tester, role).hitTestable(), findsOneWidget);
        expect(words.intersect(screen), words);
        expect(words.bottom, lessThan(note.top));
        expectWhole(tester, go(tester, role));
        expect(
          find.text(role.blurb),
          f.showBlurb ? findsOneWidget : findsNothing,
        );
        if (f.showBlurb) expectWhole(tester, find.text(role.blurb));
      }
      allClear(
        wordsOf(
          tester,
          f.showBlurb
              ? find.text(Role.values.last.blurb)
              : go(tester, Role.values.last),
        ),
      );
    });
  }

  for (final (size, top, bottom, text) in [
    (const Size(320, 568), 20.0, 0.0, 2.0),
    (const Size(360, 640), 24.0, 0.0, 2.0),
    (const Size(412, 380), 32.0, 0.0, 1.0),
    (const Size(740, 290), 24.0, 0.0, 1.3),
    (const Size(667, 375), 0.0, 0.0, 2.0),
  ]) {
    testWidgets('has everybody within reach on ${size.width.round()} by '
        '${size.height.round()} at text size $text', (tester) async {
      final school = await open(
        tester,
        size: size,
        top: top,
        bottom: bottom,
        text: text,
      );
      final f = fit(tester);
      for (final role in Role.values.reversed) {
        await tester.ensureVisible(find.text(role.label));
        await settle(tester, 100);
        await tester.tap(find.text(role.label));
        await settle(tester, 900);
        expect(tester.takeException(), isNull);
        expect(picked(tester), role);
        expect(go(tester, role).hitTestable(), findsOneWidget);
      }
      // Somebody who goes from one to the next with a keyboard sees them, too.
      final list = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      if (f.scrolls) list.jumpTo(0);
      Future<void> press(Role role, {bool back = false}) async {
        if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await settle(tester, 100);
        final name = find.text(role.label);
        expect(Focus.of(tester.element(name)).hasFocus, isTrue);
        final at = wordsOf(tester, name);
        expect(at.top, greaterThanOrEqualTo(0), reason: role.label);
        expect(at.bottom, lessThan(size.height - f.ground), reason: role.label);
      }

      for (final role in Role.values) {
        await press(role);
      }
      for (final role in Role.values.reversed.skip(1)) {
        await press(role, back: true);
      }
      if (f.scrolls) {
        // The small print and the last of them can be had out from under the
        // ground.
        list.jumpTo(list.maxScrollExtent);
        await settle(tester, 100);
        final note = wordsOf(tester, find.text(WelcomeWords.note));
        expect(note.bottom, lessThan(size.height - f.ground + 4));
        expect(
          wordsOf(tester, find.text(Role.values.last.label)).bottom,
          lessThan(note.top),
        );
      }
      await tester.tap(go(tester, Role.values.first));
      await settle(tester, 900);
      final signIn = find.widgetWithText(AppButton, 'Sign in');
      await tester.ensureVisible(signIn);
      await settle(tester, 300);
      await tester.tap(signIn);
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
      expect(school.session.role, Role.values.first);
    });
  }

  for (final role in Role.values) {
    testWidgets('leads to the app of ${role.name}', (tester) async {
      final school = await open(tester);
      await tester.tap(find.text(role.label));
      await settle(tester, 900);
      await tester.tap(find.text(WelcomeWords.goAs(role)));
      await settle(tester, 900);
      final person = school.directory.person(Cast.demoFor[role]!);
      expect(find.text(person.name), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
      await settle(tester, 1500);
      expect(tester.takeException(), isNull);
      expect(find.byType(RoleShell), findsOneWidget);
      expect(school.session.me.id, person.id);
    });
  }

  for (final announces in [true, false]) {
    testWidgets('refuses a wrong password in words, which are read out on a '
        'phone that ${announces ? 'makes' : 'makes no'} announcements', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final school = await open(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(supportsAnnounce: announces);
      await tester.tap(find.text(Role.frontDesk.label));
      await settle(tester, 700);
      await tester.tap(find.text(WelcomeWords.goAs(Role.frontDesk)));
      await settle(tester, 900);
      await tester.tap(find.text('Use another email'));
      await settle(tester, 600);
      await tester.enterText(find.byType(EditableText).last, 'sunshine');
      await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
      await settle(tester, 700);
      expect(school.session.isSignedIn, isFalse);
      final why = find.textContaining(SessionStore.demoPassword);
      expect(why, findsOneWidget);
      expect(tester.getSemantics(why), isSemantics(isLiveRegion: true));
      // The box says it again to whoever comes back to it.
      final box = find.byType(EditableText).last;
      expect(
        tester.getSemantics(box),
        isSemantics(label: 'Password', hint: tester.widget<Text>(why).data),
      );
      // It is ready for another try.
      final it = tester.state<EditableTextState>(box);
      expect(it.widget.focusNode.hasFocus, isTrue);
      final TextEditingValue(text: tried, :selection) = it.textEditingValue;
      expect(selection.textInside(tried), 'sunshine');
      await tester.enterText(box, SessionStore.demoPassword);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester, 1500);
      expect(school.session.role, Role.frontDesk);
      handle.dispose();
    });
  }

  testWidgets('takes another email', (tester) async {
    final school = await open(tester);
    final okafor = school.directory.person(Cast.okafor);
    final cho = school.directory.person(Cast.cho);
    await tester.tap(find.text(Role.teacher.label));
    await settle(tester, 900);
    await tester.tap(find.text(WelcomeWords.goAs(Role.teacher)));
    await settle(tester, 900);
    expect(find.byType(EditableText), findsNothing);
    await tester.tap(find.text('Use another email'));
    await settle(tester, 600);
    expect(find.text('Use another email').hitTestable(), findsNothing);
    // What is typed next goes into the first box, wherever that is tapped.
    final box = find.byType(EditableText).first;
    final email = tester.state<EditableTextState>(box);
    expect(email.widget.focusNode.hasFocus, isTrue);
    expect(email.textEditingValue.text, isEmpty);
    expect(find.text(okafor.email), findsOneWidget);
    // With a slip of the finger first, which brings up one that works.
    for (final typed in [cho.email.substring(1), cho.email]) {
      expect(school.session.isSignedIn, isFalse);
      expect(email.widget.focusNode.hasFocus, isTrue);
      await tester.enterText(box, typed);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester, 700);
      expect(
        find.textContaining('Leave it empty to go on as Samuel.'),
        school.session.isSignedIn ? findsNothing : findsOneWidget,
      );
    }
    await settle(tester, 900);
    expect(school.session.me.id, cho.id);
  });

  testWidgets('takes another email without a finger', (tester) async {
    await open(tester);
    await tester.tap(find.text(Role.teacher.label));
    await settle(tester, 900);
    await tester.tap(find.text(WelcomeWords.goAs(Role.teacher)));
    await settle(tester, 900);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, 700);
    final email = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(email.focusNode.hasPrimaryFocus, isTrue);
  });

  testWidgets('goes on as whoever was picked as long as no other is typed', (
    tester,
  ) async {
    final school = await open(tester);
    await tester.tap(find.text(Role.librarian.label));
    await settle(tester, 900);
    await tester.tap(find.text(WelcomeWords.goAs(Role.librarian)));
    await settle(tester, 900);
    // The second of two quick taps is not one on what is there by then.
    final link = tester.getCenter(find.text('Use another email'));
    await tester.tapAt(link);
    double top() => tester.getTopLeft(find.byType(BottomSheet)).dy;
    var before = top();
    for (var ms = 0; ms < 600; ms += 16) {
      if (ms == 208) await tester.tapAt(link);
      await tester.pump(const Duration(milliseconds: 16));
      // It only ever grows.
      expect(top(), lessThanOrEqualTo(before));
      before = top();
    }
    expect(school.session.isSignedIn, isFalse);
    await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
    await settle(tester, 1500);
    expect(school.session.role, Role.librarian);
  });

  for (final (size, top, bottom, text, calm) in [
    (const Size(320, 568), 20.0, 0.0, 1.0, false),
    (const Size(320, 568), 20.0, 0.0, 2.0, false),
    (const Size(360, 640), 24.0, 0.0, 1.0, true),
    (const Size(360, 640), 24.0, 0.0, 1.5, false),
    (const Size(360, 800), 32.0, 24.0, 1.0, false),
    (const Size(390, 844), 47.0, 34.0, 1.0, false),
    (const Size(390, 844), 47.0, 34.0, 2.0, false),
    (Screens.tablet, 24.0, 20.0, 1.0, false),
  ]) {
    testWidgets('whoever is picked looks over the sheet that signs them in on '
        '${size.width.round()} by ${size.height.round()} at text size $text'
        '${calm ? ', at once without motion' : ''}', (tester) async {
      await open(
        tester,
        size: size,
        top: top,
        bottom: bottom,
        text: text,
        calm: calm,
      );
      final list = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final end = list.maxScrollExtent;
      for (final role in Role.values) {
        await tester.ensureVisible(find.text(role.label));
        await settle(tester, 100);
        await tester.tap(find.text(role.label));
        await settle(tester, 900);
        final before = place(tester, role);
        await tester.tap(go(tester, role));
        if (calm) {
          await tester.pump();
          await tester.pump();
        } else {
          await settle(tester, 700);
        }
        final sheet = tester.getRect(find.byType(BottomSheet));
        final there = place(tester, role);
        expect(there.bottom, lessThan(sheet.top), reason: role.label);
        expect(there.top, greaterThan(0), reason: role.label);
        if (!calm) await settle(tester, 200);
        expectNoneCut(tester, top);
        // With the sheet closed again, everything is back in its place.
        await settle(tester, 400);
        await tester.tapAt(Offset(size.width / 2, sheet.top / 2));
        await settle(tester, 900);
        expect(find.byType(BottomSheet), findsNothing);
        expect(place(tester, role), before);
        expect(list.maxScrollExtent, end);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('the land goes up and down with the sheet', (tester) async {
    await open(tester);
    final land = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    Rect sheet() => tester.getRect(find.byType(BottomSheet));
    await tester.tap(find.text(Role.driver.label));
    await settle(tester, 900);
    await tester.tap(go(tester, Role.driver));
    // It never turns back, and never jumps.
    var before = land.pixels;
    for (var ms = 0; ms < 700; ms += 16) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(land.pixels, inInclusiveRange(before, before + 30));
      before = land.pixels;
    }
    expect(land.pixels, greaterThan(20));
    expectNoneCut(tester, 47);

    /// A finger pulls the sheet down as [far] as this.
    final up = land.pixels;
    Future<void> pull(double far) async {
      final Rect(:top, :height, :topCenter) = sheet();
      final finger = await tester.startGesture(topCenter + const Offset(0, 14));
      for (var by = 0.0; by < far; by += 10) {
        await finger.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 100));
      final share = (sheet().top - top) / height;
      expect(share, greaterThan(.1));
      expect(land.pixels, moreOrLessEquals(up * (1 - share), epsilon: 1));
      await finger.up();
    }

    // Not far enough to close it.
    await pull(60);
    await settle(tester, 700);
    expect(land.pixels, up);
    expectNoneCut(tester, 47);

    await pull(200);
    before = land.pixels;
    while (find.byType(BottomSheet).evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(land.pixels, inInclusiveRange(before - 30, before));
      before = land.pixels;
    }
    // Both have arrived.
    expect(land.pixels, 0);
    await settle(tester, 300);
    expectNoneCut(tester, 47);
  });

  for (final size in [const Size(844, 390), const Size(667, 325)]) {
    testWidgets('nobody loses their head on a low screen, '
        '${size.width.round()} by ${size.height.round()}', (tester) async {
      await open(tester, size: size, top: 0, bottom: 21);
      for (final role in [Role.student, Role.frontDesk]) {
        await tester.tap(find.text(role.label));
        await settle(tester, 1200);
        await tester.tap(go(tester, role));
        await settle(tester, 900);
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(place(tester, role).top, greaterThanOrEqualTo(0));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester, 900);
      }
    });
  }

  testWidgets('whoever is picked is in sight while another email is typed', (
    tester,
  ) async {
    for (final role in [Role.driver, Role.parent]) {
      await open(tester);
      await tester.tap(find.text(role.label));
      await settle(tester, 900);
      await tester.tap(go(tester, role));
      await settle(tester, 700);
      await tester.tap(find.text('Use another email'));
      await settle(tester, 900);
      expect(
        place(tester, role).bottom,
        lessThan(tester.getTopLeft(find.byType(BottomSheet)).dy),
      );
      expect(place(tester, role).top, greaterThan(47));
      expectNoneCut(tester, 47);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('there is land under the land when it goes up', (tester) async {
    await open(tester, size: Screens.tablet, top: 24, bottom: 20);
    final Size(:width, :height) = Screens.tablet;
    expect(
      find.descendant(
        of: find.byType(Crowd),
        matching: find.byType(CustomPaint),
      ),
      paints..something(
        (method, arguments) =>
            method == #drawPath &&
            [1.0, width - 1].every(
              (x) => (arguments.first as Path).contains(Offset(x, height * 2)),
            ),
      ),
    );
  });

  testWidgets('is turned while the sheet is up', (tester) async {
    await open(tester);
    await tester.tap(find.text(Role.driver.label));
    await settle(tester, 900);
    final was = place(tester, Role.driver);
    await tester.tap(go(tester, Role.driver));
    await settle(tester, 700);
    for (final size in [const Size(844, 390), Screens.phone]) {
      tester.view.physicalSize = size;
      await settle(tester, 900);
      expect(tester.takeException(), isNull);
      expect(find.byType(BottomSheet), findsOneWidget);
    }
    await tester.tapAt(const Offset(195, 60));
    await settle(tester, 900);
    expect(find.byType(BottomSheet), findsNothing);
    expect(place(tester, Role.driver), was);
    expect(shown(tester, find.text('Who')), 1);
  });

  testWidgets('the sun comes up over their picture before it opens', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    final film = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: film,
        child: SundialApp(school: demoSchool()),
      ),
    );
    await settle(tester, 3600);
    await tester.tap(find.text(Role.driver.label));
    await settle(tester, 900);
    await tester.tap(find.text(WelcomeWords.goAs(Role.driver)));
    await settle(tester, 900);
    final face = tester.getCenter(find.byType(Avatar));
    Future<Color> color() async {
      final scene =
          film.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final width = scene.size.width.round();
      final bytes = await tester.runAsync(() async {
        final image = await scene.toImage();
        final data = await image.toByteData();
        image.dispose();
        return data!;
      });
      final at = (face.dy.round() * width + face.dx.round()) * 4;
      return Color.fromARGB(
        255,
        bytes!.getUint8(at),
        bytes.getUint8(at + 1),
        bytes.getUint8(at + 2),
      );
    }

    const sun = Color(0xFFFFC93C);
    expect(await color(), isNot(sun));
    await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
    await tester.pump();
    // A slow phone needs this long to build the app, and misses nothing.
    await tester.pump(const Duration(milliseconds: 400));
    for (final ms in [80, 40, 40]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(await color(), sun);
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(await color(), isNot(sun));
    await settle(tester, 900);
    expect(find.byType(RoleShell), findsOneWidget);
  });

  testWidgets('asks first, and names nobody who is not there yet', (
    tester,
  ) async {
    useScreen(tester, Screens.phone);
    await tester.pumpWidget(SundialApp(school: demoSchool()));
    double seen(Role role) => shown(tester, find.text(role.label));
    var up = <Role>{};
    while (up.length < Role.values.length) {
      await tester.pump(const Duration(milliseconds: 16));
      final people = crowd(tester).motion.people;
      up = {
        for (final (i, role) in Role.values.indexed)
          if (!people[i].isHidden) role,
      };
      if (up.isNotEmpty) {
        expect(tester.widget<Text>(find.text('Who')).style!.color!.a, 1);
      }
      for (final role in Role.values) {
        if (!up.contains(role)) expect(seen(role), lessThan(.02));
      }
    }
    await settle(tester, 900);
    expect(Role.values.map(seen), everyElement(1));
  });

  testWidgets('keeps up with quick taps', (tester) async {
    await open(tester);
    for (final role in [...Role.values, ...Role.values.reversed]) {
      await tester.tap(find.text(role.label));
      await tester.pump(const Duration(milliseconds: 90));
      expect(picked(tester), role);
    }
    await settle(tester, 1500);
    expect(tester.takeException(), isNull);
    expect(find.text(Role.values.first.blurb), findsOneWidget);
    expect(find.text(Role.values.last.blurb), findsNothing);
    final Crowd(:motion, :plan) = crowd(tester);
    expect((motion.sun - plan.sunBehind(0)).distance, lessThan(2));
    expect(motion.land, 0);
    expect(motion.floods, isEmpty);
  });

  testWidgets('can be answered before the sun is up', (tester) async {
    useScreen(tester, Screens.phone);
    await tester.pumpWidget(SundialApp(school: demoSchool()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(Role.parent.label).hitTestable(), findsNothing);
    // A tap anywhere brings the morning on.
    await tester.tapAt(const Offset(195, 600));
    await settle(tester, 500);
    await tester.tap(find.text(Role.parent.label));
    await settle(tester, 900);
    expect(find.text(WelcomeWords.goAs(Role.parent)).hitTestable(), findsOne);
    expect(find.text(Role.parent.blurb), findsOneWidget);
  });

  for (final (size, text) in [
    (const Size(360, 640), 1.3),
    (const Size(360, 640), 2.0),
    (const Size(412, 380), 1.0),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('a tap beside the button is for nobody on '
        '${size.width.round()} by ${size.height.round()} at text size $text', (
      tester,
    ) async {
      await open(tester, size: size, top: 24, bottom: 0, text: text);
      await tester.ensureVisible(find.text(Role.student.label));
      await tester.tap(find.text(Role.student.label));
      await settle(tester, 900);
      final button = tester.getRect(
        find.ancestor(
          of: go(tester, Role.student),
          matching: find.byType(Pressable),
        ),
      );
      final list = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      for (final share in [0, .3, .6, 1]) {
        // Whoever has been scrolled behind it.
        list.jumpTo(list.maxScrollExtent * share);
        for (final at in [
          button.topCenter.translate(0, -7),
          button.topLeft.translate(12, -7),
          button.bottomCenter.translate(0, 7),
          button.centerLeft.translate(-8, 0),
          button.centerRight.translate(8, 0),
        ]) {
          await tester.tapAt(at);
          await settle(tester, 100);
          expect(picked(tester), Role.student);
          expect(find.byType(BottomSheet), findsNothing);
        }
      }
    });
  }

  for (final calm in [false, true]) {
    testWidgets('whoever is half hidden comes into sight when they are picked'
        '${calm ? ', at once without motion' : ''}', (tester) async {
      const size = Size(320, 568);
      await open(tester, size: size, top: 20, bottom: 0, text: 2, calm: calm);
      final ground = size.height - fit(tester).ground;
      final list = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      for (final (role, edge) in [(Role.driver, ground), (Role.parent, 0.0)]) {
        Rect at() => place(tester, role);
        // Cut in two by the ground, or by the top of the screen.
        final half = list.pixels + at().center.dy - edge;
        expect(half, inInclusiveRange(0, list.maxScrollExtent));
        list.jumpTo(half);
        await settle(tester, 100);
        await tester.tapAt(Offset(160, edge == 0 ? 6 : edge - 6));
        await settle(tester, calm ? 0 : 900);
        expect(picked(tester), role);
        expect(at().top, greaterThan(0));
        expect(at().bottom, lessThan(ground + 1.5));
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('everybody has their eyes open when the screen comes to rest', (
    tester,
  ) async {
    await open(tester);
    for (var i = 0; i < 24; i++) {
      // Another moment each time, half a minute after the last touch.
      await tester.pump(Duration(milliseconds: 170 * i));
      await tester.tapAt(const Offset(195, 20));
      await tester.pump(const Duration(milliseconds: 29900));
      await settle(tester, 2500);
      expect(tester.hasRunningAnimations, isFalse);
      for (final person in crowd(tester).motion.people) {
        expect(person.pose.blink, 0, reason: 'after ${i + 1}');
      }
    }
  });

  testWidgets('can be answered from a keyboard', (tester) async {
    final school = await open(tester);
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, 700);
    expect(picked(tester), Role.teacher);
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await settle(tester, 900);
    expect(find.byType(BottomSheet), findsOneWidget);
    // It closes again, and the button still has the keyboard.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester, 700);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, 900);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, 1500);
    expect(school.session.role, Role.teacher);
  });

  testWidgets('a keyboard finds nobody who is not there yet', (tester) async {
    useScreen(tester, Screens.phone);
    await tester.pumpWidget(SundialApp(school: demoSchool()));
    await tester.pump();
    var presses = 0;
    while (!crowd(tester).ready) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      presses++;
      await settle(tester, 100);
    }
    expect(presses, greaterThan(5));
    await settle(tester, 3600);
    expect(picked(tester), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester, 900);
    expect(picked(tester), isNotNull);
    expect(crowd(tester).motion.picked, crowd(tester).picked);
  });

  testWidgets('makes room when the letters get larger', (tester) async {
    await open(tester, text: 2);
    final large = crowd(tester).plan;
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    await tester.tap(find.text(Role.driver.label));
    await settle(tester, 900);
    expect(crowd(tester).plan, isNot(large));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await settle(tester, 900);
    expect(crowd(tester).plan, large);
    expect(picked(tester), Role.driver);
  });

  testWidgets('shows where to tap when its hint is tapped', (tester) async {
    await open(tester);
    double highest() =>
        [for (final person in crowd(tester).motion.people) person.lift.value]
            .reduce((a, b) => a > b ? a : b);
    await tester.tap(find.text(WelcomeWords.hint));
    var most = 0.0;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (highest() > most) most = highest();
    }
    expect(most, greaterThan(5));
    expect(picked(tester), isNull);
  });

  testWidgets('is turned with the sun in place', (tester) async {
    const tall = Size(834, 1194), wide = Size(1194, 834);
    await open(tester, size: tall, top: 24, bottom: 20);
    await tester.tap(find.text(Role.teacher.label));
    await settle(tester, 900);
    // The sun is on its way from one hill to the other.
    await tester.tap(find.text(Role.driver.label));
    for (var i = 0; i < 7; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    for (final size in [wide, tall]) {
      tester.view.physicalSize = size;
      await tester.pump();
      final Crowd(:motion, :plan) = crowd(tester);
      final there = plan.sunBehind(Role.values.indexOf(Role.driver));
      expect((motion.sun - there).distance, lessThan(1));
      await settle(tester, 900);
      expect(tester.takeException(), isNull);
      expect(find.text(WelcomeWords.goAs(Role.driver)).hitTestable(), findsOne);
    }
  });

  testWidgets('does without motion', (tester) async {
    await open(tester, calm: true);
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('Who'), findsOneWidget);
    await tester.tap(find.text(Role.librarian.label));
    await tester.pump();
    await tester.pump();
    final Crowd(:motion, :plan) = crowd(tester);
    final there = plan.sunBehind(Role.values.indexOf(Role.librarian));
    expect(motion.sun, there);
    expect(motion.floods, isEmpty);
    expect(find.text(Role.librarian.blurb), findsOneWidget);
    expect(find.text(WelcomeWords.hint), findsNothing);
    expect(
      find.text(WelcomeWords.goAs(Role.librarian)).hitTestable(),
      findsOneWidget,
    );
    await settle(tester, 300);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('is read out as a question with eight answers', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    List<String> read() => [
      for (final n in tester.semantics.simulatedAccessibilityTraversal())
        n.getSemanticsData().label,
    ];
    expect(read(), [
      WelcomeWords.name,
      WelcomeWords.question,
      for (final role in Role.values) role.label,
      WelcomeWords.hint,
      WelcomeWords.note,
    ]);
    final question = tester.getSemantics(find.text('Who'));
    expect(
      question,
      isSemantics(label: WelcomeWords.question, namesRoute: true),
    );
    expect(question.getSemanticsData().headingLevel, 1);
    await tester.tap(find.text(Role.driver.label));
    await settle(tester, 900);
    for (final role in Role.values) {
      expect(
        tester.getSemantics(find.text(role.label)),
        isSemantics(
          label: role.label,
          isButton: true,
          hasSelectedState: true,
          isSelected: role == Role.driver,
          isFocusable: true,
          hasTapAction: true,
        ),
        reason: role.label,
      );
    }
    // It is announced when it comes up.
    expect(
      tester.getSemantics(find.text(WelcomeWords.goAs(Role.driver))),
      isSemantics(
        label: WelcomeWords.goAs(Role.driver),
        isButton: true,
        isLiveRegion: true,
        isFocusable: true,
        hasTapAction: true,
      ),
    );
    expect(read(), [
      WelcomeWords.name,
      WelcomeWords.question,
      for (final role in Role.values) role.label,
      Role.driver.blurb,
      WelcomeWords.goAs(Role.driver),
      WelcomeWords.note,
    ]);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('leaves out a role that nobody has any more', (tester) async {
    final school = await open(
      tester,
      before: (s) => s.directory.setActive(Cast.mbeki, active: false),
    );
    expect(school.directory.person(Cast.mbeki).role, Role.frontDesk);
    expect(find.text(Role.frontDesk.label), findsNothing);
    expect(crowd(tester).roles, [
      for (final role in Role.values)
        if (role != Role.frontDesk) role,
    ]);
    await tester.tap(find.text(Role.driver.label));
    await settle(tester, 900);
    expect(find.text(WelcomeWords.goAs(Role.driver)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
