import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'book_art.dart';
import 'desk_rows.dart';
import 'take_back.dart';

/// Books that should be back by now: who has them, how late, and what to do.
class OverduePage extends StatefulWidget {
  const OverduePage({super.key});

  @override
  State<OverduePage> createState() => _OverduePageState();
}

class _OverduePageState extends State<OverduePage> {
  /// The row whose actions are showing.
  String? _open;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    // The reminders are in there.
    context.watch<InboxStore>();
    // Every night adds a day, and what it costs.
    context.select((SchoolClock c) => c.today);
    final fmt = context.fmt;
    final late = library.overdue;
    final fines = late.fold(0, (sum, l) => sum + library.fineFor(l));
    final longest = late.fold(1, (m, l) => math.max(m, l.daysLate(fmt.now)));
    final unasked = [
      for (final l in late)
        if (!library.remindedToday(l)) l,
    ];
    final people = {for (final l in unasked) l.personId}.length;
    return PageFrame(
      title: Feature.overdue.title,
      bottom: unasked.isEmpty
          ? null
          : AppButton(
              'Remind ${Fmt.count(people, 'person', 'people')}',
              icon: Symbols.notifications_active_rounded,
              wide: true,
              onPressed: () {
                library.remindOverdue([for (final l in unasked) l.id]);
                Haptic.success(context);
              },
            ),
      children: late.isEmpty
          ? const [
              EmptyState(
                title: 'Nothing is late',
                message: 'Every book that is out still has time left.',
              ),
            ]
          : [
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 10),
                child: StatRow(
                  children: [
                    Stat(label: 'Books late', value: '${late.length}'),
                    Stat(label: 'Fines so far', value: fmt.money(fines)),
                  ],
                ),
              ),
              Rows(
                children: [
                  for (final (i, l) in late.indexed)
                    _LateBook(
                      l,
                      key: ValueKey(l.id),
                      share: l.daysLate(fmt.now) / longest,
                      open: _open == l.id,
                      reminded: library.remindedToday(l),
                      order: i,
                      onTap: () =>
                          setState(() => _open = _open == l.id ? null : l.id),
                    ),
                ],
              ),
            ],
    );
  }
}

class _LateBook extends StatelessWidget {
  const _LateBook(
    this.loan, {
    super.key,
    required this.share,
    required this.open,
    required this.reminded,
    required this.order,
    required this.onTap,
  });

  final Loan loan;

  /// How late it is next to the latest one, to compare at a glance.
  final double share;
  final bool open;
  final bool reminded;
  final int order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryStore>();
    final person = context.watch<DirectoryStore>().person(loan.personId);
    final book = library.book(loan.bookId);
    final fmt = context.fmt;
    final type = context.type;
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: onTap,
          selected: open,
          dip: .985,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BookCover(book, width: 50),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(book.title, style: type.row),
                      Text(nameAndClass(context, person), style: type.small),
                      const SizedBox(height: 8),
                      _LateBar(share: share),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${Fmt.count(loan.daysLate(fmt.now), 'day')} late',
                              style: type.row.copyWith(
                                fontSize: 15,
                                color: p.badText,
                              ),
                            ),
                          ),
                          Text(
                            fmt.money(library.fineFor(loan)),
                            style: type.number.copyWith(fontSize: 16),
                          ),
                        ],
                      ),
                      Resize(
                        alignment: AlignmentDirectional.topStart,
                        child: !reminded
                            ? const SizedBox(width: double.infinity)
                            : Reveal(
                                order: order,
                                child: const Padding(
                                  padding: EdgeInsets.only(top: 6),
                                  child: Tag(
                                    'Reminded today',
                                    icon: Symbols.notifications_active_rounded,
                                    tone: Tone.good,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: open ? .5 : 0,
                  duration: context.motion(Motion.base),
                  child: Icon(
                    Symbols.keyboard_arrow_down_rounded,
                    color: p.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
        Unfold(
          open: open,
          child: _Actions(loan, person: person),
        ),
      ],
    );
  }
}

/// Days late as a bar, on the same scale for every row.
class _LateBar extends StatelessWidget {
  const _LateBar({required this.share});

  final double share;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: share),
      duration: context.motion(Motion.scene),
      curve: Motion.enter,
      builder: (context, t, _) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: t.clamp(.02, 1),
          child: Container(
            height: 9,
            decoration: BoxDecoration(
              color: context.colors.bad,
              borderRadius: const BorderRadiusDirectional.horizontal(
                end: Radius.circular(4),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Actions extends StatelessWidget {
  const _Actions(this.loan, {required this.person});

  final Loan loan;
  final Person person;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    // Children's books come back through whoever is at home.
    final contact = person is Student
        ? directory.guardiansOf(person.id).firstOrNull ?? person
        : person;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (contact != person)
            Text(
              'Call or chat with ${contact.displayName}, '
              '${describe(context, contact)}.',
              style: context.type.small,
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (contact.phone.isNotEmpty)
                AppButton(
                  'Call',
                  icon: Symbols.call_rounded,
                  small: true,
                  kind: ButtonKind.soft,
                  onPressed: () => callNumber(context, contact.phone),
                ),
              AppButton(
                'Chat',
                icon: Symbols.chat_rounded,
                small: true,
                kind: ButtonKind.soft,
                onPressed: () {
                  final me = context.read<SessionStore>().me;
                  final thread = context.read<ChatStore>().openWith(
                    me.id,
                    contact.id,
                  );
                  context.open(Feature.chat, arg: thread.id);
                },
              ),
              AppButton(
                'Take back',
                icon: Symbols.assignment_return_rounded,
                small: true,
                kind: ButtonKind.soft,
                onPressed: () => showTakeBack(context, loan),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
