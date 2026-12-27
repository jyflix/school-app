import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/progress/pin_viewer.dart';

import '../support/harness.dart';
import 'crawl.dart';

// Android draws its clock and its three buttons on top of the app, which only
// says whether they are to be black or white. So every page is looked at the way
// they see it, in both looks. With DEEP=1 in the environment, whatever the
// buttons and rows of each page open is looked at as well.

const _top = 28.0;
const _bottom = 48.0;
const _phone = Size(360, 780);

/// Where Android puts its clock, its battery and its three buttons, as shares
/// of the width.
const _marks = {
  'the clock': (_top, [.07, .13]),
  'the battery': (_top, [.87, .93]),
  'the buttons': (_bottom, [.21, .5, .79]),
};

Brightness? _buttons;

double _contrast(double a, double b) =>
    (math.max(a, b) + .05) / (math.min(a, b) + .05);

/// Says which of the phone's own marks cannot be made out on this page.
Future<Set<String>> _lost(WidgetTester tester) async {
  final style = SystemChrome.latestStyle!;
  // A page that says nothing about the buttons leaves them as they were.
  _buttons = style.systemNavigationBarIconBrightness ?? _buttons;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final size = view.size;
  final ratio = view.flutterView.devicePixelRatio;

  Future<ByteData> strip(double y, double height) async {
    final image = await layer.toImage(
      Offset(0, y * ratio) & Size(size.width, height) * ratio,
      pixelRatio: 1 / ratio,
    );
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!;
  }

  final lost = <String>{};
  await tester.runAsync(() async {
    final strips = {
      _top: await strip(0, _top),
      _bottom: await strip(size.height - _bottom, _bottom),
    };
    for (final MapEntry(key: name, value: (height, places)) in _marks.entries) {
      final bytes = strips[height]!;
      final light = height == _top
          ? style.statusBarIconBrightness == Brightness.light
          : _buttons == Brightness.light;
      for (final place in places) {
        var sum = 0.0;
        for (var dy = -5; dy <= 5; dy++) {
          for (var dx = -5; dx <= 5; dx++) {
            final x = (size.width * place).round() + dx;
            final y = (height / 2).round() + dy;
            final i = (y * size.width.round() + x) * 4;
            sum += Color.fromARGB(
              255,
              bytes.getUint8(i),
              bytes.getUint8(i + 1),
              bytes.getUint8(i + 2),
            ).computeLuminance();
          }
        }
        final ground = sum / 121;
        final mine = _contrast(light ? 1 : 0, ground);
        final other = _contrast(light ? 0 : 1, ground);
        if (mine < 3 && other > mine) {
          lost.add(
            '$name (${light ? 'white' : 'black'}, ${mine.toStringAsFixed(1)})',
          );
        }
      }
    }
  });
  return lost;
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('the buttons show on the first page and under its sheet', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      useScreen(tester, _phone, top: _top, bottom: _bottom);
      await tester.pumpWidget(SundialApp(school: demoSchool()));
      await settle(tester, 4000);
      expect(await _lost(tester), isEmpty);
      // The sky and the land are different for everyone.
      for (final role in Role.values) {
        await tester.tap(find.text(role.label));
        await settle(tester, 1600);
        expect(await _lost(tester), isEmpty, reason: role.label);
      }
      await tester.tap(find.text('Continue at the front desk'));
      await settle(tester, 1000);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(await _lost(tester), isEmpty);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('the clock and buttons show around a badge up close', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final school = await openApp(
        tester,
        Role.student,
        const Reader('an Android phone', _phone, top: _top, bottom: _bottom),
      );
      await openFresh(tester, school, Role.student, Feature.achievements);
      final me = school.session.me as Student;
      unawaited(
        showPin(
          tester.element(topPage),
          school.recognition.badgesFor(me.id).firstWhere((a) => a.earned),
          me,
        ),
      );
      await settle(tester, 1600);
      expect(find.byType(PinViewer), findsOneWidget);
      expect(await _lost(tester), isEmpty);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  final deep = Platform.environment['DEEP'] != null;
  for (final look in [Appearance.light, Appearance.dark]) {
    for (final role in Role.values) {
      testWidgets('${role.name}, ${look.name}: the clock and buttons show', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final problems = <String>[];
        Future<void> check(String where) async {
          for (final mark in await _lost(tester)) {
            problems.add('$where: $mark');
          }
          tester.takeException();
        }

        try {
          final reader = Reader(
            'an Android phone',
            _phone,
            look: look,
            top: _top,
            bottom: _bottom,
          );
          final school = await openApp(tester, role, reader);
          await check('at first');
          for (final feature in featuresFor(role)) {
            await openFresh(tester, school, role, feature);
            await check(feature.name);
            if (!deep) continue;
            for (final label in thingsToPress(buttons: 5, rows: 2)) {
              await openFresh(tester, school, role, feature);
              final target = pressable(label);
              if (target.evaluate().isEmpty) continue;
              await tester.ensureVisible(target.first);
              await settle(tester, 300);
              await tester.tap(target.first, warnIfMissed: false);
              await settle(tester, 900);
              await check('${feature.name}, $label');
            }
          }
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      }, timeout: const Timeout(Duration(minutes: 20)));
    }
  }
}
