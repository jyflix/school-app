import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/data/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/school.dart';

void main() {
  test('every store survives being saved and read back', () {
    final from = demoSchool();
    // A different day, so every store starts from different data.
    final to = demoSchool(DateTime(2027, 9, 8, 13));
    for (final (i, store) in from.stores.indexed) {
      final saved = jsonEncode(store.toJson());
      final other = to.stores[i];
      expect(other.key, store.key);
      other.restore((jsonDecode(saved) as Map).cast<String, Object?>());
      expect(jsonEncode(other.toJson()), saved, reason: store.key);
    }
    expect({for (final s in from.stores) s.key}, hasLength(from.stores.length));
  });

  group('SchoolStorage', () {
    late SchoolStorage storage;
    late SharedPreferencesAsync prefs;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      prefs = SharedPreferencesAsync();
      storage = SchoolStorage(prefs);
    });

    Future<School> open(DateTime at) =>
        SchoolStorage.load(SchoolClock.fixed(at), SchoolStorage(prefs));

    test('remembers who signed in and what they changed', () async {
      final first = await SchoolStorage.load(
        SchoolClock.fixed(tuesday),
        storage,
      );
      first.session.signInAs(Cast.maya);
      first.homework.submit('hw-8b-lab', Cast.maya, text: 'All done');
      await storage.flush();

      final again = await open(tuesday.add(const Duration(minutes: 5)));
      expect(again.session.me.id, Cast.maya);
      expect(
        again.homework.submission('hw-8b-lab', Cast.maya)!.text,
        'All done',
      );
      expect(again.inbox.forPerson(Cast.okafor).first.title, contains('Maya'));
    });

    test('asks everybody once who was signed in before it asked', () async {
      final first = await SchoolStorage.load(
        SchoolClock.fixed(tuesday),
        storage,
      );
      first.session
        ..signInAs(Cast.maya)
        ..setAppearance(Appearance.dark);
      first.homework.submit('hw-8b-lab', Cast.maya, text: 'All done');
      await storage.flush();
      const key = 'sundial.v1.session';
      final saved = (await prefs.getString(key))!;
      expect(saved, contains('"who"'));
      await prefs.setString(key, saved.replaceFirst('"who"', '"personId"'));

      final updated = await open(tuesday);
      expect(updated.session.isSignedIn, isFalse);
      expect(updated.session.appearance, Appearance.dark);
      expect(
        updated.homework.submission('hw-8b-lab', Cast.maya)!.text,
        'All done',
      );
    });

    test('keeps changes on later days', () async {
      final first = await SchoolStorage.load(
        SchoolClock.fixed(tuesday),
        storage,
      );
      first.homework.submit('hw-8b-lab', Cast.maya, text: 'All done');
      await storage.flush();
      final later = await open(tuesday.add(const Duration(days: 9)));
      expect(
        later.homework.submission('hw-8b-lab', Cast.maya)!.text,
        'All done',
      );
      expect(later.homework.byId('hw-8b-lab').setOn.isBefore(tuesday), isTrue);
    });

    test('one change keeps the rest of the school as it was too', () async {
      final first = await SchoolStorage.load(
        SchoolClock.fixed(tuesday),
        storage,
      );
      first.timetable.assignCover(first.timetable.covers.first.id, Cast.okafor);
      await storage.flush();
      final later = await open(tuesday.add(const Duration(days: 1)));
      for (final (i, store) in first.stores.indexed) {
        expect(
          jsonEncode(later.stores[i].toJson()),
          jsonEncode(store.toJson()),
          reason: store.key,
        );
      }
    });

    test('refreshes untouched demo data, but stays signed in', () async {
      final first = await SchoolStorage.load(
        SchoolClock.fixed(tuesday),
        storage,
      );
      first.session.signInAs(Cast.bell);
      await storage.flush();
      final later = await open(tuesday.add(const Duration(days: 30)));
      expect(later.session.me.id, Cast.bell);
      expect(later.homework.byId('hw-8b-lab').setOn.isAfter(tuesday), isTrue);
    });

    test('starts clean when the saved data cannot be read', () async {
      await prefs.setString('sundial.v1.session', '{"who": 4');
      final s = await open(tuesday);
      expect(s.session.isSignedIn, isFalse);
      expect(s.directory.students, isNotEmpty);
    });

    test('still opens when the device will not store anything', () async {
      SharedPreferencesAsyncPlatform.instance = _FullDisk();
      final broken = SchoolStorage(SharedPreferencesAsync());
      final s = await SchoolStorage.load(SchoolClock.fixed(tuesday), broken);
      s.session.signInAs(Cast.maya);
      s.homework.submit('hw-8b-lab', Cast.maya, text: 'All done');
      await broken.flush();
      await broken.clear();
      expect(s.homework.submission('hw-8b-lab', Cast.maya)!.text, 'All done');
    });

    test('clearing forgets everything', () async {
      final first = await SchoolStorage.load(
        SchoolClock.fixed(tuesday),
        storage,
      );
      first.session.signInAs(Cast.maya);
      await storage.flush();
      await storage.clear();
      expect(await prefs.getKeys(), isEmpty);
      expect((await open(tuesday)).session.isSignedIn, isFalse);
    });
  });
}

/// Refuses every read and write.
base class _FullDisk extends SharedPreferencesAsyncPlatform {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('No space left on device');
}
