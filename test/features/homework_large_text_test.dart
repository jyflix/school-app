import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:school_app/app/nav.dart';
import 'package:school_app/core/core.dart';
import 'package:school_app/data/data.dart';

import '../crawl/crawl.dart';
import '../support/harness.dart';

const _small = Reader('a small phone', Screens.small, textScale: 1.6, top: 20);

Future<void> _open(WidgetTester tester, String link) async {
  final context = tester
      .state<NavigatorState>(find.byType(Navigator).last)
      .context;
  context.openLink(link);
  await settle(tester, 1200);
}

Future<void> _show(WidgetTester tester, Finder what) async {
  await Scrollable.ensureVisible(tester.element(what), alignment: .5);
  await settle(tester, 300);
}

/// Handed in by six of twenty, a day late, and half of that marked.
Homework _late(School school) {
  final homework = school.homework.assign(
    classId: '8B',
    subjectId: 'science',
    teacherId: Cast.okafor,
    title: 'Why the sky is blue',
    brief: 'Explain it to someone in Grade 5.',
    dueOn: DateTime(2026, 3, 16, 10, 10),
  );
  for (final (i, s) in school.directory.studentsIn('8B').take(6).indexed) {
    school.homework.submit(homework.id, s.id, text: 'Because of the air.');
    if (i.isEven) school.homework.returnWork(homework.id, s.id, score: 20);
  }
  return homework;
}

List<RenderParagraph> _texts() => [
  for (final e in find.byType(RichText).evaluate())
    e.renderObject! as RenderParagraph,
];

/// Amounts on the page whose unit has gone to the next line.
Set<String> _apart() {
  final amount = RegExp(
    r'\d+:\d\d\s[ap]m|\d+\s(to\smark|marked|min|points?|pages?)\b',
  );
  return {
    for (final text in _texts())
      for (final m in amount.allMatches(text.text.toPlainText()))
        if (text.getBoxesForSelection(
              TextSelection(baseOffset: m.start, extentOffset: m.end),
            )
            case [final first, ..., final last]
            when (first.top - last.top).abs() > 6)
          '"${m[0]}" in "${text.text.toPlainText()}"',
  };
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('with large text an amount and its unit stay together', (
    tester,
  ) async {
    final apart = <String>{};
    Future<void> read(String link) async {
      await _open(tester, link);
      final page = tester
          .state<ScrollableState>(
            find
                .descendant(of: topPage, matching: find.byType(Scrollable))
                .first,
          )
          .position;
      apart.addAll(_apart());
      while (page.extentAfter > 0) {
        page.jumpTo((page.pixels + 300).clamp(0, page.maxScrollExtent));
        await settle(tester, 200);
        apart.addAll(_apart());
      }
    }

    for (final reader in const [
      _small,
      Reader('less large', Screens.small, textScale: 1.3),
      Reader('a phone', Screens.phone, textScale: 1.6),
    ]) {
      final school = await openApp(tester, Role.teacher, reader);
      final homework = _late(school);
      await read('homework');
      await read('homework:${homework.id}');
      await read('homework:new-8B');
      school.session.signInAs(school.directory.studentsIn('8B')[1].id);
      await settle(tester, 1500);
      await read('homework:${homework.id}');
    }
    expect(apart, isEmpty);
  });

  testWidgets('a comment to pick can be read to the end', (tester) async {
    final school = await openApp(tester, Role.teacher, _small);
    await _open(tester, 'marking:${_late(school).id}');
    await _show(tester, find.text('Read the question again'));
    final cut = [
      for (final text in _texts())
        if (text.didExceedMaxLines) text.text.toPlainText(),
    ];
    expect(cut, isNot(contains('Read the question again')));
    await shot(tester, 'large-quick');
  });

  testWidgets('who has the work can be read to the end', (tester) async {
    await openApp(tester, Role.student, _small);
    await _open(tester, 'homework');
    await tester.tap(find.text('Handed in'));
    await settle(tester, 900);
    final row = find.textContaining('Ms Moreno, handed in');
    await _show(tester, row);
    final text = tester.renderObject<RenderParagraph>(
      find.descendant(of: row, matching: find.byType(RichText)),
    );
    expect(text.didExceedMaxLines, isFalse);
    await shot(tester, 'large-sent');
  });

  testWidgets('the words of the switch are the same size', (tester) async {
    await openApp(tester, Role.student, _small);
    await _open(tester, 'homework');
    final heights = {
      for (final word in ['To do', 'Handed in', 'Marked'])
        tester
            .getSize(
              find.descendant(
                of: find.byWidgetPredicate((w) => w is Segments),
                matching: find.text(word),
              ),
            )
            .height,
    };
    expect(heights, hasLength(1));
    await shot(tester, 'large-switch');
  });

  testWidgets('an amount keeps clear of the buttons beside it', (tester) async {
    await openApp(tester, Role.teacher, _small);
    await _open(tester, 'homework:new-8B');
    final field = find.byType(CountField).last;
    // The longest there is.
    tester.widget<CountField>(field).onChanged(115);
    await _show(tester, field);
    final amount = tester.getRect(find.text('1 h 55 min'));
    Rect button(IconData icon) => tester.getRect(
      find.ancestor(
        of: find.descendant(of: field, matching: find.byIcon(icon)),
        matching: find.byType(Pressable),
      ),
    );
    expect(amount.left - button(Symbols.remove_rounded).right, greaterThan(6));
    expect(button(Symbols.add_rounded).left - amount.right, greaterThan(6));
    expect(splitWords(tester), isEmpty);
    expect(tester.takeException(), isNull);
    await shot(tester, 'large-amount');
  });
}
