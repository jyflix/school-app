import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';
import '../trip/big_action.dart';
import 'check_result.dart';
import 'fuel_gauge.dart';
import 'past_checks.dart';
import 'walk_round.dart';

/// The driver's walk round the bus before setting off.
class CheckPage extends StatelessWidget {
  const CheckPage({super.key});

  @override
  Widget build(BuildContext context) =>
      // What was fine yesterday says nothing about today.
      _Check(key: ValueKey(context.select((SchoolClock c) => c.today)));
}

class _Check extends StatefulWidget {
  const _Check({super.key});

  @override
  State<_Check> createState() => _CheckState();
}

class _CheckState extends State<_Check> {
  final _scroll = ScrollController();
  final _odometer = TextEditingController();
  final _note = TextEditingController();
  final _noteField = GlobalKey();
  final _odometerField = GlobalKey();

  var _marks = blankMarks();

  /// Null until it is set, so the last known level shows meanwhile.
  int? _fuel;
  bool _tried = false;
  int _nudge = 0;

  /// Doing today's check over again.
  bool _again = false;

  /// Null follows the phone's text size and screen reader.
  bool? _asList;

  @override
  void dispose() {
    _scroll.dispose();
    _odometer.dispose();
    _note.dispose();
    super.dispose();
  }

  /// The last level, rounded to what the buttons can set.
  int _lastFuel(VehicleCheck? last) =>
      ((last?.fuelPercent ?? 50) / 5).round() * 5;

  int? get _reading => int.tryParse(_odometer.text.replaceAll(',', ''));
  bool get _failed => _marks.values.contains(false);

  /// Whether anything is filled in. Doing the check over again starts with the
  /// number [today]'s had.
  bool _begun(VehicleCheck? today) =>
      _marks.values.any((m) => m != null) ||
      _note.text.trim().isNotEmpty ||
      (_reading ?? today?.odometer) != today?.odometer;

  String? _odometerProblem(VehicleCheck? last) {
    final reading = _reading;
    if (reading == null) return 'Type the number on the dashboard.';
    if (last == null) return null;
    if (reading < last.odometer) {
      return 'It was ${grouped(last.odometer)} last time, so it cannot be less.';
    }
    if (reading > last.odometer + 2000) {
      return 'That is ${grouped(reading - last.odometer)} more than last time. '
          'Check the number.';
    }
    return null;
  }

  String? get _noteProblem => _failed && _note.text.trim().isEmpty
      ? 'Say what is wrong, so the office can fix it.'
      : null;

  void _mark(String name, bool fine) {
    fine ? Haptic.success(context) : Haptic.warn(context);
    setState(() => _marks = {..._marks, name: fine});
  }

  void _refuse(GlobalKey? field) {
    Haptic.warn(context);
    setState(() {
      _tried = true;
      _nudge++;
    });
    final target = field?.currentContext;
    if (target == null) {
      _toTop();
      return;
    }
    Scrollable.ensureVisible(
      target,
      alignment: .3,
      duration: context.motion(Motion.slow),
      curve: Motion.move,
    );
  }

  void _toTop() {
    if (!_scroll.hasClients) return;
    context.calm
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: Motion.slow, curve: Motion.move);
  }

  void _save(BusRoute route, VehicleCheck? last) {
    if (_marks.containsValue(null)) return _refuse(null);
    if (_odometerProblem(last) != null) return _refuse(_odometerField);
    if (_noteProblem != null) return _refuse(_noteField);
    FocusManager.instance.primaryFocus?.unfocus();
    context.read<TransportStore>().saveCheck(
      VehicleCheck(
        routeId: route.id,
        date: context.fmt.now,
        passed: {
          for (final name in TransportStore.checklist) name: _marks[name]!,
        },
        fuelPercent: _fuel ?? _lastFuel(last),
        odometer: _reading!,
        note: _note.text.trim(),
      ),
    );
    setState(() {
      _again = false;
      _tried = false;
    });
    _toTop();
  }

  void _startAgain(VehicleCheck today) => setState(() {
    _again = true;
    _marks = blankMarks();
    _fuel = today.fuelPercent;
    _odometer.text = '${today.odometer}';
    _note.text = '';
  });

  @override
  Widget build(BuildContext context) {
    final transport = context.watch<TransportStore>();
    final me = context.watch<SessionStore>().me;
    final route = transport.routeOfDriver(me.id);
    if (route == null) {
      return const PageFrame(
        title: 'Bus check',
        children: [
          EmptyState(
            title: 'You have no bus yet',
            message: 'The check opens once the office gives you a route.',
          ),
        ],
      );
    }
    final today = transport.checkToday(route.id);
    final past = [
      for (final c in transport.checksFor(route.id))
        if (c != today) c,
    ];
    final showResult = today != null && !_again;
    final asList =
        _asList ??
        (MediaQuery.textScalerOf(context).scale(1) >= 1.35 ||
            MediaQuery.accessibleNavigationOf(context));

    return KeepWriting(
      fields: [_odometer, _note],
      begun: () => !showResult && _begun(today),
      loss: 'What you have checked so far will be lost.',
      stay: 'Keep checking',
      child: PageFrame(
        title: 'Bus check',
        subtitle: '${route.plate}, ${route.name}',
        controller: _scroll,
        actions: [
          if (!showResult)
            RoundButton(
              icon: asList
                  ? Symbols.directions_bus_rounded
                  : Symbols.format_list_bulleted_rounded,
              label: asList ? 'Show the bus' : 'Show as a list',
              onTap: () => setState(() => _asList = !asList),
            ),
        ],
        bottom: showResult
            ? null
            : BigAction(
                'Save the check',
                onTap: () => _save(route, past.firstOrNull),
              ),
        children: [
          if (showResult)
            CheckResult(today, onAgain: () => _startAgain(today))
          else ...[
            SwapBlock(
              value: asList,
              child: asList
                  ? Shake(
                      trigger: _nudge,
                      child: WalkList(marks: _marks, onMark: _mark),
                    )
                  : WalkRound(marks: _marks, onMark: _mark, nudge: _nudge),
            ),
            if (_tried && _marks.containsValue(null))
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Look at everything first. '
                  '${Fmt.count(_marks.values.where((m) => m == null).length, 'thing')} '
                  'to go.',
                  style: context.type.small.copyWith(
                    color: context.colors.badText,
                  ),
                ),
              ),
            const SizedBox(height: 34),
            FuelField(
              percent: _fuel ?? _lastFuel(past.firstOrNull),
              onChanged: (n) => setState(() => _fuel = n),
            ),
            const SizedBox(height: 22),
            AppField(
              key: _odometerField,
              label: 'Odometer',
              controller: _odometer,
              hint: past.isEmpty ? null : grouped(past.first.odometer),
              help: past.isEmpty
                  ? null
                  : 'It was ${grouped(past.first.odometer)} '
                        '${context.fmt.dayInline(past.first.date)}.',
              error: _tried ? _odometerProblem(past.firstOrNull) : null,
              keyboard: TextInputType.number,
              formatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(7),
              ],
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 18),
            AppField(
              key: _noteField,
              label: _failed ? 'What is wrong' : 'Note, if you have one',
              controller: _note,
              lines: 3,
              error: _tried ? _noteProblem : null,
              onChanged: (_) => setState(() {}),
            ),
          ],
          PastChecks(past),
        ],
      ),
    );
  }
}
