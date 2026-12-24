import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'data/clock.dart';
import 'data/storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final clock = SchoolClock()..start();
  final storage = SchoolStorage(SharedPreferencesAsync());
  final school = await SchoolStorage.load(clock, storage);
  runApp(SundialApp(school: school, storage: storage));
}
