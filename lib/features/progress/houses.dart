import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'fit.dart';
import 'house_race.dart';
import 'steady.dart';
import 'student_scope.dart';

/// The house race, the standings, and who is earning the points.
class HousesPage extends StatefulWidget {
  const HousesPage({super.key});

  @override
  State<HousesPage> createState() => _HousesPageState();
}

class _HousesPageState extends State<HousesPage> {
  final _race = GlobalKey<HouseRaceState>();

  /// Houses home so far. The standings fill in as each one arrives, so they
  /// never give away the finish.
  int _home = 0;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final race = context.watch<RecognitionStore>().houseRace;
    final marked = switch (session.me) {
      Student me => {me.house: 'Yours'},
      Guardian me => _families(directory.childrenOf(me.id)),
      _ => const <House, String>{},
    };
    return PageFrame(
      title: Feature.houses.title,
      bottom: session.role.isStaff
          ? AppButton(
              'Give merits',
              icon: Symbols.star_rounded,
              wide: true,
              onPressed: () => context.open(Feature.merits),
            )
          : null,
      children: steady(context, [
        HouseRace(
          key: _race,
          race: race,
          marked: marked,
          onArrive: (n) {
            if (mounted) setState(() => _home = n);
          },
        ),
        const SizedBox(height: 18),
        _Standings(
          race: race,
          mine: session.me is Student ? (session.me as Student).house : null,
          home: _home,
          onAgain: context.calm
              ? null
              : () {
                  setState(() => _home = 0);
                  _race.currentState?.again();
                },
        ),
        const _Leaders(),
      ]),
    );
  }

  static Map<House, String> _families(List<Student> children) {
    final out = <House, String>{};
    for (final c in children) {
      out.update(
        c.house,
        (names) => '$names, ${c.firstName}',
        ifAbsent: () => c.firstName,
      );
    }
    return out;
  }
}

/// The four places. Each is empty until the house that took it is home.
class _Standings extends StatelessWidget {
  const _Standings({
    required this.race,
    required this.mine,
    required this.home,
    required this.onAgain,
  });

  final List<Standing> race;
  final House? mine;

  /// How many houses have arrived, last place first.
  final int home;

  /// Null when there is no race to watch.
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) {
    final done = home >= race.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Swap(
                value: done,
                child: Text(
                  done ? _headline() : 'Standings',
                  style: context.type.title,
                ),
              ),
            ),
            if (onAgain != null)
              AnimatedOpacity(
                opacity: done ? 1 : 0,
                duration: context.motion(Motion.base),
                child: IgnorePointer(
                  ignoring: !done,
                  child: RoundButton(
                    icon: Symbols.replay_rounded,
                    label: 'Run the race again',
                    onTap: onAgain!,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Rows(
          indent: 34,
          children: [
            for (final (i, s) in race.indexed)
              _Place(
                place: i + 1,
                standing: s,
                ahead: i == 0 ? null : race[i - 1],
                known: i >= race.length - home,
              ),
          ],
        ),
      ],
    );
  }

  String _headline() {
    final first = race.first, second = race[1];
    final lead = first.points - second.points;
    final own = race.indexWhere((s) => s.house == mine);
    if (own > 0) {
      final ahead = race[own - 1], here = race[own];
      final gap = ahead.points - here.points;
      return gap == 0
          ? '${here.house.label} is level with ${ahead.house.label}'
          : 'Your house is ${ordinal(own + 1)}, '
                '${Fmt.count(gap, 'point')} behind ${ahead.house.label}';
    }
    if (lead == 0) {
      return '${first.house.label} and ${second.house.label} are level';
    }
    return own == 0
        ? 'Your house leads by ${Fmt.count(lead, 'point')}'
        : '${first.house.label} leads by ${Fmt.count(lead, 'point')}';
  }
}

class _Place extends StatelessWidget {
  const _Place({
    required this.place,
    required this.standing,
    required this.ahead,
    required this.known,
  });

  final int place;
  final Standing standing;

  /// The house one place better, or null for the leader.
  final Standing? ahead;
  final bool known;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final (:house, :points) = standing;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 20 + MediaQuery.textScalerOf(context).scale(14),
            child: Text(
              '$place',
              style: type.number.copyWith(
                fontSize: 21,
                color: known ? null : context.colors.inkFaint,
              ),
            ),
          ),
          Expanded(
            child: AnimatedOpacity(
              opacity: known ? 1 : 0,
              duration: context.motion(Motion.base),
              child: AnimatedSlide(
                offset: Offset(0, known ? 0 : .3),
                duration: context.motion(Motion.slow),
                curve: Motion.enter,
                child: Row(
                  children: [
                    IconMark(house.icon, color: house.color),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(house.label, style: type.row),
                          Text(switch (ahead) {
                            null => 'In front',
                            final a when a.points == points =>
                              'Level with ${a.house.label}',
                            final a =>
                              '${a.points - points} behind ${a.house.label}',
                          }, style: type.small),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('$points', style: type.number.copyWith(fontSize: 21)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _By { house, schoolClass }

/// The students with the most merit points, in one house or one class.
class _Leaders extends StatefulWidget {
  const _Leaders();

  @override
  State<_Leaders> createState() => _LeadersState();
}

class _LeadersState extends State<_Leaders> {
  _By _by = _By.house;
  House? _house;
  String? _classId;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final store = context.watch<RecognitionStore>();
    final focus = session.role.isStaff ? null : session.focusStudent;
    final house = _house ?? focus?.house ?? store.houseRace.first.house;
    final classId =
        _classId ??
        focus?.classId ??
        switch (session.me) {
          Staff(:final homeroomId?) => homeroomId,
          _ => directory.classes.first.id,
        };
    final top = switch (_by) {
      _By.house =>
        store
            .leaders(take: directory.students.length)
            .where((e) => e.student.house == house)
            .take(5)
            .toList(),
      _By.schoolClass => store.leaders(classId: classId, take: 5),
    };
    return Section(
      title: 'Most merit points',
      top: 34,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Segments(
            options: const [
              (_By.house, 'By house'),
              (_By.schoolClass, 'By class'),
            ],
            value: _by,
            onChanged: (v) => setState(() => _by = v),
          ),
          const SizedBox(height: 14),
          if (_by == _By.house)
            Choices<House>(
              key: const ValueKey(_By.house),
              options: [for (final h in House.values) (h, h.label)],
              value: house,
              onChanged: (h) => setState(() => _house = h),
            )
          else
            Choices<String>(
              key: const ValueKey(_By.schoolClass),
              options: [for (final c in directory.classes) (c.id, c.id)],
              value: classId,
              onChanged: (c) => setState(() => _classId = c),
            ),
          const SizedBox(height: 8),
          if (top.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                _by == _By.house
                    ? 'Nobody in ${house.label} has merit points yet.'
                    : 'Nobody in $classId has merit points yet.',
                style: context.type.small,
              ),
            )
          else
            for (final (i, e) in top.indexed)
              Reveal(
                key: ValueKey((_by, e.student.id)),
                order: i,
                child: _Leader(
                  // Equal points share a place.
                  place: 1 + top.where((o) => o.points > e.points).length,
                  student: e.student,
                  points: e.points,
                  best: top.first.points,
                  detail: _by == _By.house
                      ? directory.classById(e.student.classId).label
                      : e.student.house.label,
                ),
              ),
        ],
      ),
    );
  }
}

class _Leader extends StatelessWidget {
  const _Leader({
    required this.place,
    required this.student,
    required this.points,
    required this.best,
    required this.detail,
  });

  final int place;
  final Student student;
  final int points;
  final int best;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final type = context.type;
    final total = Fmt.count(points, 'point');
    return RowTile(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(22),
            child: Text('$place', style: type.number),
          ),
          Avatar(student),
        ],
      ),
      title: student.name,
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              if (student.id == me.id) 'You',
              if (context.cramped) glue(total),
              glue(detail),
            ].join(', '),
            style: type.small,
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: ProgressLine(
              points / best,
              color: student.house.color,
              height: 5,
            ),
          ),
        ],
      ),
      trailing: context.cramped ? null : Text(total, style: type.number),
      onTap: me.role.isStaff
          ? () => context.open(Feature.studentProfile, arg: student.id)
          : null,
    );
  }
}
