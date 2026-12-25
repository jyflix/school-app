import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness.dart';

/// Has the phone's camera and photo library answer with [answer].
void answerPictures(Object? Function(MethodCall call) answer) {
  const channel = MethodChannel('plugins.flutter.io/image_picker');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async => answer(call));
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
}

/// A photo of a page from an exercise book, as a file.
Future<File> photoOfWork(
  WidgetTester tester, {
  Size size = const Size(800, 700),
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xFF8A6B4A), BlendMode.src);
  canvas
    ..translate(60, 30)
    ..rotate(-.05)
    ..drawRect(
      Rect.fromLTWH(0, 40, size.width - 100, size.height - 80),
      Paint()..color = const Color(0xFFF4F1E8),
    );
  for (final (i, line) in const [
    '24 ÷ 3 = 8',
    '8 × 4 = 32',
    '24 + 32 = 56 students',
  ].indexed) {
    TextPainter(
        text: TextSpan(
          text: line,
          style: const TextStyle(
            fontFamily: 'RedPen',
            fontSize: 62,
            color: Color(0xFF2C3E70),
          ),
        ),
        textDirection: TextDirection.ltr,
      )
      ..layout()
      ..paint(canvas, Offset(50, 110 + i * 130));
  }
  return (await tester.runAsync(() async {
    final image = await recorder.endRecording().toImage(
      size.width.round(),
      size.height.round(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final folder = Directory.systemTemp.createTempSync('homework');
    addTearDown(() => folder.deleteSync(recursive: true));
    return File('${folder.path}/page.png')
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  }))!;
}

/// Reading a photo takes real time, in several steps.
Future<void> untilRead(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Picks a photo for the page a student is writing on.
Future<void> addPhoto(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Add a photo'));
  await tester.pump();
  await tester.tap(find.text('Add a photo'));
  await settle(tester, 600);
  await tester.tap(find.text('Choose from your photos'));
  await settle(tester, 600);
  await untilRead(tester);
}
