import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/app.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../support/harness.dart';

/// Someone uses the app without looking: taps whatever is there, drags, types
/// nonsense, goes back, puts the phone away. Nothing they do may break the app,
/// empty the screen, or be lost when the school is saved.
///
/// They go the same way every time. To send them on a longer walk, or another
/// one:
///
/// ```bash
/// STEPS=400 SEED=7 flutter test test/crawl/wander_test.dart
/// ```
void main() {
  final steps = int.parse(Platform.environment['STEPS'] ?? '40');
  final seed = int.parse(Platform.environment['SEED'] ?? '1');

  setUpAll(loadAppFonts);

  for (final role in Role.values) {
    testWidgets('the ${role.name} can wander about', (tester) async {
      final walk = _Walk(tester, role, seed);
      final report = FlutterError.onError;
      FlutterError.onError = (details) => walk.note(details.toString());
      await walk.begin();
      for (var i = 0; i < steps; i++) {
        await walk.step();
      }
      await walk.end();
      FlutterError.onError = report;
      expect(walk.trouble.join('\n\n'), isEmpty);
    }, timeout: const Timeout(Duration(minutes: 20)));
  }
}

class _Walk {
  _Walk(this.tester, this.role, int seed)
    : _dice = Random(seed * 1000 + role.index),
      _phone = _Phone.values[(seed + role.index) % _Phone.values.length];

  final WidgetTester tester;
  final Role role;
  final Random _dice;
  final _Phone _phone;

  /// What went wrong, each once, with the way there.
  final trouble = <String>[];
  final _seen = <String>{};
  final _way = <String>[];

  late final (School, void Function(Duration)) _world = tickingSchool();
  School get _school => _world.$1;

  void note(String what) {
    if (!_seen.add(what.split('\n').take(4).join())) return;
    final way = _way.skip(max(0, _way.length - 10)).join(' > ');
    trouble.add('After $way:\n${what.split('\n').take(40).join('\n')}');
  }

  Future<void> begin() async {
    useScreen(tester, _phone.size);
    tester.platformDispatcher.textScaleFactorTestValue = _phone.textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // Printing, calling and picking a photo leave the app. Nothing comes back.
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final away in const [
      MethodChannel('net.nfet.printing'),
      MethodChannel('plugins.flutter.io/url_launcher'),
      MethodChannel('plugins.flutter.io/image_picker'),
    ]) {
      messenger.setMockMethodCallHandler(away, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(away, null));
    }
    _school.session
      ..signInAs(Cast.demoFor[role]!)
      ..learnSun();
    await tester.pumpWidget(SundialApp(school: _school));
    await settle(tester, 2500);
  }

  Future<void> step() async {
    final act = switch (_dice.nextInt(100)) {
      < 66 => _tap,
      < 74 => _drag,
      < 80 => _poke,
      < 88 => _type,
      < 95 => _goBack,
      < 97 => _wait,
      < 98 => _hold,
      _ => _putAway,
    };
    try {
      await act();
    } on Object catch (error, stack) {
      note('$error\n$stack');
    }
    // Sometimes the next thing happens before this one has finished.
    for (var frame = _dice.nextInt(4) == 0 ? 7 : 0; frame < 9; frame++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _moveKeyboard();
    for (final text in tester.widgetList<Text>(
      find.byType(Text).hitTestable(),
    )) {
      if (_forProgrammers.hasMatch(text.data ?? '')) {
        note('Nobody should read "${text.data}".');
      }
    }
    if (_way.length % 25 == 0) await _pause();
  }

  Future<void> end() async {
    await _pause();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  static final _forProgrammers = RegExp(
    r'\bnull\b|Instance of|\bNaN\b|Infinity|\$\{|Closure:',
  );

  /// Lets everything come to rest, and looks at what is left.
  Future<void> _pause() async {
    await settle(tester, 1500);
    if (find.byType(Text).hitTestable().evaluate().isEmpty) {
      note('There is not a word on the screen.');
    }
    final saved = savedForm(_school);
    final opened = savedForm(reopened(_school));
    for (final MapEntry(key: store, value: was) in saved.entries) {
      if (opened[store] != was) note('Saving changes the $store store.');
    }
  }

  Element? _any(Finder finder) {
    final found = finder.hitTestable().evaluate().toList();
    return found.isEmpty ? null : found[_dice.nextInt(found.length)];
  }

  Offset _middle(Element element) {
    final box = element.renderObject! as RenderBox;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  /// A few of the words on something, to tell it from the rest.
  String _name(Element element) {
    final words = <String>[];
    void visit(Element child) {
      if (child.widget case Text(:final data?)) words.add(data);
      if (child.widget case RoundButton(:final label)) words.add(label);
      if (words.length < 3) child.visitChildren(visit);
    }

    visit(element);
    return words.join(', ');
  }

  Future<void> _tap() async {
    final target = _any(
      find.byWidgetPredicate((w) => w is Pressable && w.onTap != null),
    );
    if (target == null) return _goBack();
    _way.add('tap ${_name(target)}');
    await tester.tapAt(_middle(target));
  }

  Future<void> _hold() async {
    final target = _any(find.byType(Pressable));
    if (target == null) return;
    _way.add('hold ${_name(target)}');
    final finger = await tester.startGesture(_middle(target));
    await tester.pump(const Duration(milliseconds: 1200));
    await finger.up();
  }

  /// Anywhere but the very edges, where the phone itself listens.
  Offset get _somewhere => Offset(
    _dice.nextDouble() * _phone.size.width,
    50 + _dice.nextDouble() * (_phone.size.height - 90),
  );

  Future<void> _poke() async {
    _way.add('poke');
    await tester.tapAt(_somewhere);
  }

  Future<void> _drag() async {
    final by = _dice.nextBool()
        ? Offset(0, (_dice.nextDouble() - .65) * 700)
        : Offset((_dice.nextDouble() - .5) * 500, 0);
    _way.add('drag ${by.dx.round()}, ${by.dy.round()}');
    await tester.timedDragFrom(
      _somewhere,
      by,
      const Duration(milliseconds: 160),
    );
  }

  static final _nonsense = [
    ...['', '   ', 'a', 'Hello there', '8B', 'Ünïcödé & <b>', '🙂🙂'],
    ...['0', '-5', '3.5', '12', '99999999999', 'long ' * 90],
  ];

  Future<void> _type() async {
    final field = _any(find.byType(EditableText));
    if (field == null) return;
    final what = _nonsense[_dice.nextInt(_nonsense.length)];
    _way.add('type ${what.length > 20 ? 'a lot' : '"$what"'}');
    await tester.enterText(find.byWidget(field.widget), what);
    if (_dice.nextInt(4) == 0) {
      await tester.testTextInput.receiveAction(TextInputAction.done);
    }
  }

  Future<void> _goBack() async {
    _way.add('back');
    await tester.binding.handlePopRoute();
  }

  Future<void> _wait() async {
    final minutes = _dice.nextInt(45);
    _way.add('wait $minutes minutes');
    _world.$2(Duration(minutes: minutes));
    _school.clock.wake();
  }

  Future<void> _putAway() async {
    _way.add('put the phone away');
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  /// The keyboard comes up under whatever is being typed in.
  Future<void> _moveKeyboard() async {
    final typing =
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<EditableText>() !=
        null;
    if (typing == tester.view.viewInsets.bottom > 0) return;
    tester.view.viewInsets = FakeViewPadding(bottom: typing ? 290 : 0);
    await tester.pump(const Duration(milliseconds: 60));
  }
}

enum _Phone {
  usual(Screens.phone),
  small(Screens.small),
  largeText(Screens.phone, textScale: 1.6);

  const _Phone(this.size, {this.textScale = 1});

  final Size size;
  final double textScale;
}
