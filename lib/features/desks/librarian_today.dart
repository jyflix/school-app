import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'desk_rows.dart';
import 'lending_desk.dart';
import 'reservations.dart';
import 'shelf.dart';
import 'shelf_wood.dart';
import 'take_back.dart';

/// The librarian's day: what is out, what is late, and who is coming by.
class LibrarianToday extends StatelessWidget {
  const LibrarianToday({super.key});

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final ready = library.reservations.where((r) => r.ready).toList();
    return TodayFrame(
      momentAt: (minute) => bellMoment(context, minute),
      children: [
        const Padding(padding: EdgeInsets.only(top: 22), child: _OutNow()),
        const SizedBox(height: 18),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: AppButton(
                'Lend',
                icon: Symbols.approval_rounded,
                // A page of its own, since the tab may have been left on the
                // other side.
                onPressed: () => context.push(const LendingDesk()),
              ),
            ),
            Expanded(
              child: AppButton(
                'Take back',
                kind: ButtonKind.soft,
                onPressed: () =>
                    context.push(const LendingDesk(takingBack: true)),
              ),
            ),
          ],
        ),
        if (ready.isNotEmpty)
          Section(
            title: 'Ready to collect',
            action: 'All reserved',
            onAction: () => context.open(Feature.reservations),
            child: Rows(
              indent: 56,
              children: [for (final r in ready.take(3)) ReadyRow(r)],
            ),
          ),
        _DueNext(today: today),
        const _MostBorrowed(),
        _AtTheDesk(today: today),
      ],
    );
  }
}

/// The two numbers that matter, over a shelf with one spine for every book that
/// is out. The late ones stand proud of the rest.
class _OutNow extends StatelessWidget {
  const _OutNow();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final type = context.type;
    final p = context.colors;
    final out = library.openLoans;
    final late = library.overdue.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Pressable(
                onTap: () => context.push(const LendingDesk(takingBack: true)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CountUp(out.length, style: type.figure),
                    Text('books out', style: type.body),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Pressable(
                onTap: () => context.open(Feature.overdue),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CountUp(
                      late,
                      style: type.figure.copyWith(
                        color: late > 0 ? p.badText : null,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (late > 0) ...[
                          Icon(
                            Symbols.error_rounded,
                            fill: 1,
                            size: 19,
                            color: p.badText,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(child: Text('overdue', style: type.body)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (out.isNotEmpty) ...[
          const SizedBox(height: 8),
          _OutShelf(out, late: late),
        ],
      ],
    );
  }
}

class _OutShelf extends StatelessWidget {
  const _OutShelf(this.loans, {required this.late});

  /// Soonest due first, so the late ones lead.
  final List<Loan> loans;
  final int late;

  static const _raised = 13.0;

  @override
  Widget build(BuildContext context) {
    final library = context.read<LibraryStore>();
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final each = math.min(15.0, (box.maxWidth - 16) / loans.length - 1.5);
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: context.motion(const Duration(milliseconds: 900)),
            builder: (context, t, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 84,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 1.5,
                    children: [
                      const SizedBox(width: 6.5),
                      for (final (i, l) in loans.indexed)
                        Transform.translate(
                          offset: Offset(
                            0,
                            i < late ? -_raised * _pull(t, i) : 0,
                          ),
                          child: BookSpine(
                            library.book(l.bookId),
                            width: each,
                            height: 52 + stableUnit('mini/${l.bookId}') * 13,
                          ),
                        ),
                    ],
                  ),
                ),
                const Board(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Late books are pulled up one after another.
  double _pull(double t, int i) => Motion.pop.transform(
    ((t - .3 - math.min(i, 8) * .05) / .3).clamp(0.0, 1.0),
  );
}

/// What comes back today, or what comes back next when nothing does.
class _DueNext extends StatelessWidget {
  const _DueNext({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final directory = context.watch<DirectoryStore>();
    final fmt = context.fmt;
    final ahead = [
      for (final l in library.openLoans)
        if (daysBetween(today, l.dueOn) >= 0) l,
    ];
    if (ahead.isEmpty) return const SizedBox.shrink();
    final day = ahead.first.dueOn;
    final due = ahead.where((l) => sameDay(l.dueOn, day)).toList();
    final isToday = sameDay(day, today);
    return Section(
      title: isToday ? 'Due back today' : 'Due back next',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isToday)
            Text(
              'Nothing is due today. ${fmt.weekday(day)} is next.',
              style: context.type.small,
            ),
          Rows(
            indent: 56,
            children: [
              for (final l in due.take(4))
                BookRow(
                  library.book(l.bookId),
                  subtitle: nameAndClass(context, directory.person(l.personId)),
                  end: LoanTag(l),
                  onTap: () => showTakeBack(context, l),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MostBorrowed extends StatelessWidget {
  const _MostBorrowed();

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final popular = library.popular(take: 10);
    if (popular.isEmpty) return const SizedBox.shrink();
    final times = {for (final p in popular) p.book.id: p.times};
    final side = PageFrame.margin(context);
    return Section(
      title: 'Most borrowed',
      child: EdgeToEdge(
        child: Bookcase(
          books: Bookcase.oneShelf([
            for (final p in popular) p.book,
          ], MediaQuery.widthOf(context) - side * 2),
          place: 'today',
          margin: side,
          tab: (book, _) => '${times[book.id]}\u00d7',
        ),
      ),
    );
  }
}

/// What has crossed the desk since this morning.
class _AtTheDesk extends StatelessWidget {
  const _AtTheDesk({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final directory = context.watch<DirectoryStore>();
    final fmt = context.fmt;
    final p = context.colors;
    final activity = library.activityOn(today);
    final lent = library.issuedOn(today);
    final back = library.returnedOn(today);
    return Section(
      title: 'Over the desk today',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            activity.isEmpty
                ? 'Nothing lent or taken back yet.'
                : '$lent lent, $back taken back.',
            style: context.type.small,
          ),
          Rows(
            indent: 58,
            children: [
              for (final l in activity.take(5))
                RowTile(
                  leading: IconMark(
                    l.isOut
                        ? Symbols.arrow_outward_rounded
                        : Symbols.arrow_downward_rounded,
                    quiet: true,
                    color: l.isOut ? p.accent : p.goodText,
                    label: l.isOut ? 'Lent' : 'Taken back',
                  ),
                  title: library.book(l.bookId).title,
                  subtitle:
                      '${l.isOut ? 'Lent to' : 'Back from'} '
                      '${directory.nameOf(l.personId)}, '
                      '${fmt.time(l.returnedOn ?? l.issuedOn)}',
                ),
            ],
          ),
        ],
      ),
    );
  }
}
