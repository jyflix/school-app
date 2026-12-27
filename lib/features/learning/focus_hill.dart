import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/on_time.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'on_hill.dart';

/// Where a focus session has got to.
enum FocusStage { choosing, running, paused, done }

/// A session that was kept, and when the studying stopped.
typedef SavedSession = ({int minutes, DateTime at});

/// What someone chose after asking to stop early.
enum StopAnswer { keep, drop, carryOn }

/// Offers to keep what has been done so far.
Future<StopAnswer?> askToKeep(BuildContext context, int minutes) =>
    showSheet<StopAnswer>(
      context,
      title: 'Stop here?',
      message: 'You have done ${Fmt.minutes(minutes)}. Do you want to keep it?',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            'Stop and keep ${Fmt.minutes(minutes)}',
            wide: true,
            onPressed: () => Navigator.pop(context, StopAnswer.keep),
          ),
          const SizedBox(height: 8),
          AppButton(
            'Carry on',
            wide: true,
            kind: ButtonKind.soft,
            onPressed: () => Navigator.pop(context, StopAnswer.carryOn),
          ),
          const SizedBox(height: 6),
          AppButton(
            'Stop without keeping it',
            wide: true,
            kind: ButtonKind.plain,
            onPressed: () => Navigator.pop(context, StopAnswer.drop),
          ),
        ],
      ),
    );

/// Everything written on the hill of the focus timer: the time left, and what
/// can be done about it.
class FocusHill extends StatelessWidget {
  const FocusHill({
    super.key,
    required this.stage,
    required this.minutes,
    required this.subjectId,
    required this.secondsLeft,
    required this.endsAt,
    required this.saved,
    required this.onMinutes,
    required this.onSubject,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onStop,
    required this.onAgain,
  });

  final FocusStage stage;
  final int minutes;
  final String? subjectId;
  final ValueNotifier<int> secondsLeft;
  final DateTime Function() endsAt;

  /// Set once a session is done.
  final SavedSession? saved;
  final ValueChanged<int> onMinutes;
  final ValueChanged<String?> onSubject;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;
  final VoidCallback onAgain;

  static const lengths = [15, 25, 45];

  /// Keeps the time in one place while what is under it changes.
  static Widget _fromTheTop(Widget? current, List<Widget> old) =>
      Stack(alignment: Alignment.topCenter, children: [...old, ?current]);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            0,
            10,
            0,
            18 + MediaQuery.paddingOf(context).bottom,
          ),
          child: AnimatedSwitcher(
            duration: context.motion(Motion.slow),
            transitionBuilder: fadeThrough,
            layoutBuilder: _fromTheTop,
            child: switch (saved) {
              final saved? when stage == FocusStage.done => _Done(
                key: const ValueKey('done'),
                saved: saved,
                subjectId: subjectId,
                onAgain: onAgain,
              ),
              _ => _clock(context),
            },
          ),
        ),
      ),
    ),
  );

  Widget _clock(BuildContext context) {
    final type = context.type;
    final choosing = stage == FocusStage.choosing;
    return Column(
      key: const ValueKey('clock'),
      children: [
        ValueListenableBuilder(
          valueListenable: secondsLeft,
          builder: (context, seconds, _) => _BigTime(seconds),
        ),
        const SizedBox(height: 4),
        Swap(
          value: stage == FocusStage.paused,
          alignment: Alignment.center,
          child: DefaultTextStyle.merge(
            style: type.row.copyWith(color: Colors.white),
            child: stage == FocusStage.paused
                ? const Text('Paused')
                : _Sunset(endsAt),
          ),
        ),
        const SizedBox(height: 22),
        AnimatedSwitcher(
          duration: context.motion(Motion.base),
          transitionBuilder: fadeThrough,
          layoutBuilder: _fromTheTop,
          child: choosing ? _choices(context) : _controls(context),
        ),
      ],
    );
  }

  Widget _choices(BuildContext context) {
    final side = PageFrame.margin(context);
    return Column(
      key: const ValueKey('choices'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in lengths)
                HillPill(
                  Fmt.minutes(m),
                  selected: m == minutes,
                  onTap: () => onMinutes(m),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: side),
          child: Row(
            spacing: 8,
            children: [
              HillPill(
                'Anything',
                selected: subjectId == null,
                onTap: () => onSubject(null),
              ),
              for (final id in DirectoryStore.examSubjects)
                HillPill(
                  DirectoryStore.subject(id).name,
                  icon: SubjectLook.of(id).icon,
                  selected: subjectId == id,
                  onTap: () => onSubject(id),
                ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: HillButton('Start', wide: true, onTap: onStart),
        ),
      ],
    );
  }

  Widget _controls(BuildContext context) {
    final running = stage == FocusStage.running;
    final subject = subjectId;
    return Column(
      key: const ValueKey('controls'),
      children: [
        if (subject != null) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                SubjectLook.of(subject).icon,
                color: Colors.white,
                size: 22,
                fill: 1,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  DirectoryStore.subject(subject).name,
                  style: context.type.heading.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
        Padding(
          padding: EdgeInsets.symmetric(horizontal: PageFrame.margin(context)),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: HillButton(
                  'Stop',
                  icon: Symbols.stop_rounded,
                  quiet: true,
                  wide: true,
                  onTap: onStop,
                ),
              ),
              Expanded(
                child: HillButton(
                  running ? 'Pause' : 'Carry on',
                  icon: running
                      ? Symbols.pause_rounded
                      : Symbols.play_arrow_rounded,
                  wide: true,
                  onTap: running ? onPause : onResume,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// When the session ends. While someone is still choosing, that is later by
/// every minute they take.
class _Sunset extends StatelessWidget {
  const _Sunset(this.endsAt);

  final DateTime Function() endsAt;

  @override
  Widget build(BuildContext context) {
    watchMinute(context);
    return Text('Sunset at ${context.fmt.time(endsAt())}');
  }
}

/// Minutes and seconds left, as large as the hill allows.
class _BigTime extends StatelessWidget {
  const _BigTime(this.seconds);

  final int seconds;

  @override
  Widget build(BuildContext context) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return Semantics(
      headingLevel: 1,
      label: '$m minutes and $s seconds left',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.2),
            style: context.type.figure.copyWith(
              fontSize: 112,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// After sunset: what this session added to its day.
class _Done extends StatelessWidget {
  const _Done({
    super.key,
    required this.saved,
    required this.subjectId,
    required this.onAgain,
  });

  final SavedSession saved;
  final String? subjectId;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final me = context.watch<SessionStore>().focusStudent;
    final (:minutes, :at) = saved;
    // Not always today: the time may have run out while the app was closed.
    final day = context.fmt.dayInline(at);
    final total = context.watch<LearningStore>().focusMinutes(me.id, on: at);
    final subject = subjectId;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: PageFrame.margin(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            headingLevel: 1,
            child: Text(
              subject == null
                  ? '${Fmt.minutes(minutes)} done'
                  : '${Fmt.minutes(minutes)} of '
                        '${DirectoryStore.subject(subject).name} done',
              textAlign: TextAlign.center,
              style: type.title.copyWith(color: Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: CountUp(
              total,
              from: total - minutes,
              duration: const Duration(milliseconds: 1600),
              style: type.figure.copyWith(fontSize: 88, color: Colors.white),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            total == 1 ? 'minute $day' : 'minutes $day',
            textAlign: TextAlign.center,
            style: type.row.copyWith(color: Colors.white),
          ),
          const SizedBox(height: 28),
          HillButton(
            'Done',
            wide: true,
            onTap: () => Navigator.maybePop(context),
          ),
          const SizedBox(height: 8),
          HillButton('Go again', wide: true, quiet: true, onTap: onAgain),
        ],
      ),
    );
  }
}
