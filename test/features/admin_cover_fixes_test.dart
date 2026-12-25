import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/app/feature.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';
import 'package:school_app/features/admin/cover_plan.dart';

import '../support/harness.dart';
import '../support/page_steps.dart';

void main() {
  setUpAll(loadAppFonts);

  /// Signs someone off from today to Friday.
  void takeOff(School s, String id) {
    s.leave.apply(
      personId: id,
      requestedBy: id,
      kind: LeaveKind.sick,
      from: s.clock.today,
      to: addDays(s.clock.today, 3),
      reason: 'Flu.',
    );
    s.leave.decide(s.leave.madeBy(id).first.id, approve: true);
  }

  final fillAll = find.byWidgetPredicate(
    (w) => w is AppButton && w.label.startsWith('Fill all'),
  );

  testWidgets('filling every lesson shares them out, and tells each once', (
    tester,
  ) async {
    final s = demoSchool();
    takeOff(s, Cast.okafor);
    int covers(String id) =>
        s.timetable.covers.where((c) => c.coverTeacherId == id).length;
    final teachers = s.directory.teachers;
    final had = {
      for (final t in teachers) t.id: (covers(t.id), s.inbox.unread(t.id)),
    };
    await openPage(tester, s, Feature.cover, as: Cast.cho);
    await press(tester, fillAll, 3000);
    expect(find.text('Every lesson has a teacher'), findsOneWidget);
    for (final t in teachers) {
      for (var i = 0; i < 4; i++) {
        final lessons = s.timetable.teacherDay(t.id, addDays(tuesday, i));
        final taken = lessons.where((l) => l.isCovered).length;
        final who = '${t.name}, day $i';
        expect(taken, lessThan(2), reason: who);
        if (taken == 0) continue;
        expect(lessons.length, lessThan(TimetableStore.slots), reason: who);
      }
      final (before, unread) = had[t.id]!;
      expect(
        s.inbox.unread(t.id) - unread,
        covers(t.id) > before ? 1 : 0,
        reason: t.name,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('filling every lesson by mistake is undone at once', (
    tester,
  ) async {
    final s = demoSchool();
    takeOff(s, Cast.okafor);
    List<int> unread() => [
      for (final t in s.directory.teachers) s.inbox.unread(t.id),
    ];
    final before = unread();
    final open = coversOpen(s.timetable).length;
    await openPage(tester, s, Feature.cover, as: Cast.cho, size: Screens.phone);
    await press(tester, fillAll);
    expect(coversOpen(s.timetable), isEmpty);
    await press(tester, find.text('Undo'));
    expect(coversOpen(s.timetable), hasLength(open));
    expect(unread(), before);
    expect(tester.takeException(), isNull);
  });

  test('nobody is asked again, or for their last free lesson, too early', () {
    final s = demoSchool();
    for (final id in [Cast.okafor, Cast.costa, Cast.moreno]) {
      takeOff(s, id);
    }
    final timetable = s.timetable;
    int covers(String id, DateTime day) =>
        timetable.teacherDay(id, day).where((l) => l.isCovered).length;
    int free(String id, DateTime day) =>
        TimetableStore.slots - timetable.teacherDay(id, day).length;
    for (final c in coversOpen(timetable)) {
      final order = [for (final x in candidatesFor(timetable, c)) x.teacher.id];
      for (final (i, a) in order.indexed) {
        for (final b in order.skip(i + 1)) {
          if (free(a, c.date) == 1) expect(free(b, c.date), 1);
          if (covers(a, c.date) > covers(b, c.date)) {
            expect(free(b, c.date), 1);
          }
        }
      }
      timetable.assignCover(c.id, order.first);
    }
  });
}
