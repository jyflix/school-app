import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'dish_art.dart';
import 'lunch_menu.dart';

/// What the kitchen has to cook, in numbers that can be read from across the
/// room.
class KitchenPage extends StatefulWidget {
  const KitchenPage({super.key});

  @override
  State<KitchenPage> createState() => _KitchenPageState();
}

class _KitchenPageState extends State<KitchenPage> {
  bool _next = false;

  @override
  Widget build(BuildContext context) {
    final canteen = context.watch<CanteenStore>();
    final directory = context.watch<DirectoryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final fmt = context.fmt;
    final after = nextSchoolDay(today);
    final day = _next ? after : today;
    final orders = canteen.ordersOn(day);
    // Rebuilds when today's lunch is over.
    final served = context.select((SchoolClock _) => canteen.isOver(day));
    final counts = canteen.kitchenCount(day);
    final menu = canteen.menuOn(day);
    // The menu's order, so a dish keeps its place whatever sells best.
    final dishes = [...menu]
      ..sort((a, b) => a.kind.index.compareTo(b.kind.index));
    final stop = <(Student, List<DishClash>)>[], careful = <Student>[];
    for (final o in orders) {
      if (directory.find(o.studentId) case final Student s
          when s.allergies.isNotEmpty) {
        final found = canteen.clashes(o);
        found.isEmpty ? careful.add(s) : stop.add((s, found));
      }
    }
    careful.sort((a, b) => a.name.compareTo(b.name));
    stop.sort((a, b) => a.$1.name.compareTo(b.$1.name));

    return PageFrame(
      title: 'Lunch',
      children: [
        Segments(
          options: [(false, fmt.day(today)), (true, fmt.day(after))],
          value: _next,
          onChanged: (v) => setState(() => _next = v),
        ),
        const SizedBox(height: 22),
        if (menu.isEmpty)
          EmptyState(
            title: 'No lunch today',
            message: 'The canteen opens again on ${fmt.weekday(after)}.',
            moment: 1.25,
          )
        else ...[
          _Ordered(
            // Stays the same widget when the page has finished moving in, or the
            // bar would fill up a second time.
            key: GlobalObjectKey(context),
            orders.length,
            of: directory.students.length,
          ),
          // Ordered before the allergy was known.
          if (stop.isNotEmpty && !served)
            Section(
              title: 'Do not serve',
              child: Rows(
                indent: 58,
                children: [
                  for (final (s, found) in stop)
                    RowTile(
                      leading: Avatar(s),
                      title: '${s.displayName}, ${s.classId}',
                      subtitleWidget: StatusLine(
                        clashLine(found),
                        icon: Symbols.block_rounded,
                        tone: Tone.bad,
                      ),
                    ),
                ],
              ),
            ),
          Section(
            title: orders.isEmpty ? 'On the menu' : 'To cook',
            child: Rows(
              children: [
                for (final d in dishes)
                  _CookRow(
                    d,
                    key: ValueKey(d.id),
                    count: orders.isEmpty ? null : counts[d] ?? 0,
                  ),
              ],
            ),
          ),
          if (careful.isNotEmpty)
            Section(
              title: 'Take care with',
              child: Rows(
                indent: 58,
                children: [
                  for (final s in careful)
                    PersonTile(
                      s,
                      subtitle:
                          '${s.classId}, allergic to '
                          '${Fmt.list([for (final a in s.allergies) a.toLowerCase()])}',
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// How many students have ordered so far.
class _Ordered extends StatelessWidget {
  const _Ordered(this.count, {super.key, required this.of});

  final int count;
  final int of;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Odometer('$count', style: type.figure.copyWith(fontSize: 58)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'of ${Fmt.count(of, 'student')} '
                  '${count == 1 ? 'has' : 'have'} ordered',
                  style: type.body,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: ProgressLine(of == 0 ? 0 : count / of, height: 12),
          ),
        ],
      ),
    );
  }
}

class _CookRow extends StatelessWidget {
  const _CookRow(this.dish, {super.key, required this.count});

  final Dish dish;

  /// Null while nobody has ordered anything, when a column of zeros would say
  /// nothing.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final count = this.count;
    // With large text the number goes under the picture, so that the words have
    // room.
    final below = context.largeText || context.cramped;
    final picture = Opacity(
      opacity: count == 0 ? .4 : 1,
      child: DishArt(dish, width: 78),
    );
    final number = count == null
        ? null
        : Odometer(
            '$count',
            style: type.figure.copyWith(
              fontSize: 44,
              color: count == 0 ? p.inkFaint : null,
            ),
          );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            if (below) Column(children: [picture, ?number]) else picture,
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dish.name, style: type.heading),
                  Text(containsLine(dish), style: type.small),
                ],
              ),
            ),
            if (!below && number != null) ...[
              const SizedBox(width: 12),
              number,
            ],
          ],
        ),
      ),
    );
  }
}
