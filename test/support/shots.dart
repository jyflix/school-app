import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the real fonts, so tests lay text out the way phones do.
Future<void> loadAppFonts() async {
  if (_loaded) return;
  _loaded = true;
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        File(f).readAsBytes().then((b) => ByteData.view(b.buffer)),
      );
    }
    await loader.load();
  }

  final config = File('.dart_tool/package_config.json').readAsStringSync();
  final symbols = RegExp(
    r'"name":\s*"material_symbols_icons",\s*"rootUri":\s*"file://([^"]+)"',
  ).firstMatch(config)!.group(1)!;
  const dir = 'assets/fonts';
  await Future.wait([
    load('Gabarito', [
      for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold'])
        '$dir/Gabarito-$w.ttf',
    ]),
    load('AtkinsonNext', [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        '$dir/AtkinsonHyperlegibleNext-$w.ttf',
    ]),
    load('RedPen', ['$dir/Kalam-Bold.ttf']),
    load('packages/material_symbols_icons/MaterialSymbolsRounded', [
      '$symbols/lib/fonts/MaterialSymbolsRounded.ttf',
    ]),
  ]);
}

bool _loaded = false;

/// Saves what is on screen as `$SHOTS/<name>.png`. Does nothing when the SHOTS
/// environment variable is not set, so tests can call it freely.
Future<void> shot(WidgetTester tester, String name, {double scale = 1}) async {
  final dir = Platform.environment['SHOTS'];
  if (dir == null) return;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final ratio = view.flutterView.devicePixelRatio;
    final image = await layer.toImage(
      Offset.zero & (view.size * ratio),
      pixelRatio: scale / ratio,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('$dir/$name.png')..parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
