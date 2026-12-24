import 'dart:ui' show FlutterView;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'data/clock.dart';
import 'data/storage.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await SystemChrome.setPreferredOrientations(
    _isPhone(binding.platformDispatcher.views.first)
        ? [DeviceOrientation.portraitUp]
        : [],
  );
  final clock = SchoolClock()..start();
  final storage = SchoolStorage(SharedPreferencesAsync());
  final school = await SchoolStorage.load(clock, storage);
  runApp(SundialApp(school: school, storage: storage));
}

/// Phones stay upright. Tablets and unfolded foldables turn freely.
bool _isPhone(FlutterView view) {
  final screen = view.display;
  return screen.size.shortestSide / screen.devicePixelRatio < 600;
}
