import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'clock.dart';
import 'models/json.dart';
import 'school.dart';
import 'stores/store.dart';

/// Keeps the school on the device between launches.
///
/// Each store is saved under its own key, a moment after it last changed, so a
/// burst of edits costs one write. When the device refuses to store anything,
/// the app still works; it just starts afresh next time.
class SchoolStorage {
  SchoolStorage(this._prefs);

  static const _prefix = 'sundial.v1.';
  static const _seededOn = '${_prefix}seededOn';
  static const _seenAt = '${_prefix}seenAt';
  static const _delay = Duration(milliseconds: 600);

  final SharedPreferencesAsync _prefs;
  final _timers = <String, Timer>{};
  final _pending = <String, SchoolStore>{};

  static Future<School> load(SchoolClock clock, SchoolStorage storage) =>
      storage._load(clock);

  Future<School> _load(SchoolClock clock) async {
    final saved = <String, Json>{};
    try {
      // The clock setting changes what "today" means, so read it before the
      // demo school is built around today's date.
      final session = await _read('session');
      if (session != null) {
        saved['session'] = session;
        clock.useRealTime = session.flag('realTime');
      }
      final seen = DateTime.tryParse(await _prefs.getString(_seenAt) ?? '');
      if (seen != null && (session?.flag('changedDemo') ?? false)) {
        clock.continueFrom(seen);
      }
      final seeded = await _prefs.getString(_seededOn);
      final fresh =
          seeded == dayKey(clock.today) ||
          (session?.flag('changedDemo') ?? false);
      final school = School.demo(clock);
      for (final store in school.stores) {
        // Untouched demo data from another day is rebuilt around today.
        if (store.key != 'session' && !fresh) continue;
        final json = saved[store.key] ?? await _read(store.key);
        if (json != null) store.restore(json);
      }
      if (!fresh) await _save(_seededOn, dayKey(clock.today));
      _watch(school);
      return school;
    } on Object catch (error, stack) {
      // Saved data from an older version may not fit. Start clean instead of
      // refusing to open.
      debugPrint('Could not restore saved data: $error\n$stack');
      await clear();
      clock.startOver();
      final school = School.demo(clock);
      await _save(_seededOn, dayKey(clock.today));
      _watch(school);
      return school;
    }
  }

  /// Starts saving a school that replaced the loaded one.
  Future<void> watch(School school) async {
    await _save(_seededOn, dayKey(school.clock.today));
    _watch(school);
    school.stores.forEach(_queue);
  }

  Future<Json?> _read(String key) async {
    final raw = await _prefs.getString('$_prefix$key');
    return raw == null
        ? null
        : (jsonDecode(raw) as Map).cast<String, Object?>();
  }

  void _watch(School school) {
    for (final store in school.stores) {
      store.addListener(() {
        if (store.key != 'session' && !school.session.changedDemo) {
          // The whole school is built around one day. From the first change on
          // all of it is kept, or tomorrow the rest would be built around
          // tomorrow and no longer fit what was saved.
          school.session.noteChange();
          school.stores.forEach(_queue);
        }
        _queue(store);
      });
    }
  }

  void _queue(SchoolStore store) {
    _pending[store.key] = store;
    _timers[store.key]?.cancel();
    _timers[store.key] = Timer(_delay, () => unawaited(_write(store)));
  }

  Future<void> _write(SchoolStore store) async {
    _pending.remove(store.key);
    await _save('$_prefix${store.key}', jsonEncode(store.toJson()));
    await _save(_seenAt, store.now.toIso8601String());
  }

  Future<void> _save(String key, String value) async {
    try {
      await _prefs.setString(key, value);
    } on Object catch (error) {
      debugPrint('Could not save $key: $error');
    }
  }

  /// Writes anything still waiting. Called when the app goes to the background.
  Future<void> flush() async {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    await Future.wait([for (final s in _pending.values.toList()) _write(s)]);
  }

  /// Forgets everything saved on this device.
  Future<void> clear() async {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _pending.clear();
    try {
      final keys = await _prefs.getKeys();
      for (final key in keys.where((k) => k.startsWith(_prefix))) {
        await _prefs.remove(key);
      }
    } on Object catch (error) {
      debugPrint('Could not clear saved data: $error');
    }
  }
}
