import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'badge.dart';
import 'badge_hero.dart';
import 'badge_rail.dart';
import 'desk_rows.dart';
import 'sign_in.dart';
import 'visitor_sheet.dart';

/// Who is visiting the school now, and who has been.
class VisitorsPage extends StatelessWidget {
  const VisitorsPage({super.key});

  static const _place = 'visitors';

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    // Keeps "53 min" moving.
    context.select((SchoolClock c) => c.minuteOfDay);
    final inside = desk.inside;
    final gone = desk.visitors.where((v) => !v.isInside).toList();
    final days = {for (final v in gone) dayOf(v.arrivedAt)}.take(5);
    final fmt = context.fmt;
    final side = PageFrame.margin(context);
    return PageFrame(
      title: Feature.visitors.title,
      floating: FloatingAction(
        'Sign in a visitor',
        icon: Symbols.badge_rounded,
        onTap: () => signInVisitor(context, place: _place),
      ),
      slivers: [
        PageFrame.gutter(
          context,
          sliver: SliverToBoxAdapter(child: _Count(inside.length)),
        ),
        if (hasLargeText(context))
          PageFrame.gutter(
            context,
            sliver: SliverToBoxAdapter(
              child: Rows.folding(
                indent: 66,
                children: [
                  for (final v in inside) _InsideRow(v, key: ValueKey(v.id)),
                ],
              ),
            ),
          )
        else
          SliverToBoxAdapter(
            child: BadgeRail(
              inside,
              place: _place,
              margin: side,
              onTap: (v) => showVisitor(context, v),
              below: (_, v) => _UnderBadge(v),
            ),
          ),
        PageFrame.gutter(
          context,
          sliver: SliverToBoxAdapter(
            child: FoldingColumn(
              children: [
                for (final (i, day) in days.indexed)
                  Reveal(
                    key: ValueKey(day),
                    order: i + 3,
                    child: Section(
                      title: sameDay(day, fmt.now)
                          ? 'Earlier today'
                          : fmt.day(day),
                      child: Rows.folding(
                        indent: 56,
                        children: [
                          for (final v in gone)
                            if (sameDay(v.arrivedAt, day))
                              _PastVisit(v, key: ValueKey(v.id)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// How many are inside, as the first thing on the page.
class _Count extends StatelessWidget {
  const _Count(this.inside);

  final int inside;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Reveal(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 10,
        children: [
          CountUp(inside, style: context.type.figure),
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Text(
              inside == 0 ? 'inside. Nobody is visiting.' : 'inside now',
              style: context.type.heading,
            ),
          ),
        ],
      ),
    ),
  );
}

String _howLong(BuildContext context, Visitor v) =>
    switch (context.fmt.now.difference(v.arrivedAt).inMinutes) {
      < 1 => 'Just arrived',
      final m => Fmt.minutes(m),
    };

class _UnderBadge extends StatelessWidget {
  const _UnderBadge(this.visitor);

  final Visitor visitor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      spacing: 8,
      children: [
        Text(_howLong(context, visitor), style: context.type.row),
        AppButton(
          'Sign out',
          small: true,
          kind: ButtonKind.soft,
          onPressed: () => signOutVisitor(context, visitor),
        ),
      ],
    ),
  );
}

/// The same as a badge on the rail, for large text.
class _InsideRow extends StatelessWidget {
  const _InsideRow(this.visitor, {super.key});

  final Visitor visitor;

  @override
  Widget build(BuildContext context) {
    final host = context.read<DirectoryStore>().nameOf(visitor.hostId);
    return RoomyRow(
      leading: BadgeHero(
        place: VisitorsPage._place,
        visitor: visitor,
        brief: true,
        child: VisitorBadge(visitor, width: 52),
      ),
      title: visitor.name,
      subtitle:
          'Badge ${visitor.badge}, seeing $host. '
          '${_howLong(context, visitor)}',
      end: AppButton(
        'Sign out',
        small: true,
        kind: ButtonKind.soft,
        onPressed: () => signOutVisitor(context, visitor),
      ),
      onTap: () => showVisitor(context, visitor),
    );
  }
}

class _PastVisit extends StatelessWidget {
  const _PastVisit(this.visitor, {super.key});

  final Visitor visitor;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final host = context.read<DirectoryStore>().nameOf(visitor.hostId);
    final Visitor(:arrivedAt, :leftAt) = visitor;
    final left = sameDay(arrivedAt, leftAt!)
        ? fmt.time(leftAt)
        : fmt.dayTimeInline(leftAt);
    return RowTile(
      leading: BadgeNumber(visitor.badge),
      title: visitor.name,
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${visitor.purpose}, with $host', style: context.type.small),
          Text('${fmt.time(arrivedAt)} to $left', style: context.type.caption),
        ],
      ),
      onTap: () => showVisitor(context, visitor),
    );
  }
}
