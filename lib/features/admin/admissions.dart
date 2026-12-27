import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'applicant_card.dart';
import 'applicant_page.dart';
import 'applicants.dart';
import 'class_choice.dart';
import 'enquiry_form.dart';
import 'stage_path.dart';

/// Everyone on their way into the school: a road with five stops, and the
/// people waiting at the one that is chosen.
class AdmissionsPage extends StatefulWidget {
  const AdmissionsPage({super.key});

  @override
  State<AdmissionsPage> createState() => _AdmissionsPageState();
}

class _AdmissionsPageState extends State<AdmissionsPage> {
  final _path = GlobalKey<StagePathState>();
  final _faces = <String, GlobalKey>{};

  /// Cards on their way out, with the stop they are leaving.
  final _leaving = <String, AdmissionStage>{};
  String? _arriving;

  /// The last person to get a class on this visit.
  String? _joined;
  AdmissionStage? _picked;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Opens at the first stop where someone is waiting.
    _picked ??= AdmissionStage.values.firstWhere(
      (s) => context.read<AdmissionsStore>().at(s).isNotEmpty,
      orElse: () => AdmissionStage.enquiry,
    );
  }

  Future<void> _move(Applicant a, AdmissionStage to) async {
    final store = context.read<AdmissionsStore>();
    final from = a.stage;
    if (to == AdmissionStage.enrolled) {
      final place = await chooseClassFor(context, a);
      if (place == null || !mounted) return;
      store.enrol(a.id, place.id, by: context.read<SessionStore>().me.id);
      _travel(a, from, to, onLand: () => setState(() => _joined = a.id));
      return;
    }
    store.move(a.id, to);
    _travel(a, from, to);
    Toast.show(
      context,
      '${a.name} moved to ${to.label}',
      action: 'Undo',
      onAction: () {
        // They may have been moved on again, or taken off the list.
        if (!store.at(to).any((x) => x.id == a.id)) return;
        store.move(a.id, from);
        if (!mounted) return;
        _path.currentState?.travel(faceOf(a), from: to, to: from);
        setState(() {
          _leaving.remove(a.id);
          _arriving = a.id;
        });
      },
    );
  }

  void _travel(
    Applicant a,
    AdmissionStage from,
    AdmissionStage to, {
    VoidCallback? onLand,
  }) {
    final face = _faces[a.id];
    _path.currentState?.travel(
      faceOf(a),
      from: from,
      to: to,
      start: face == null ? null : rectOf(face),
      onLand: onLand,
    );
    // With motion off the card simply goes.
    if (!context.calm) setState(() => _leaving[a.id] = from);
  }

  Future<void> _add() async {
    final id = await context.push<String>(const EnquiryForm());
    if (id == null || !mounted) return;
    final a = context.read<AdmissionsStore>().applicants.firstWhere(
      (a) => a.id == id,
    );
    setState(() {
      _picked = AdmissionStage.enquiry;
      _arriving = id;
    });
    _path.currentState?.travel(
      faceOf(a),
      from: null,
      to: AdmissionStage.enquiry,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AdmissionsStore>();
    final stage = _picked!;
    final here = [
      for (final a in store.applicants)
        if (a.stage == stage || _leaving[a.id] == stage) a,
    ]..sort((a, b) => a.enquiredOn.compareTo(b.enquiredOn));

    return PageFrame(
      title: 'Admissions',
      bottom: AppButton(
        'New enquiry',
        icon: Symbols.add_rounded,
        wide: true,
        onPressed: _add,
      ),
      children: [
        StagePath(
          key: _path,
          counts: {
            for (final s in AdmissionStage.values) s: store.at(s).length,
          },
          value: stage,
          onChanged: (s) => setState(() {
            _picked = s;
            _arriving = null;
          }),
        ),
        _Joined(_joined),
        Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 14),
          child: Swap(
            value: stage,
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    headingLevel: 2,
                    child: Text(stage.label, style: context.type.title),
                  ),
                  const SizedBox(height: 2),
                  Text(stage.todo, style: context.type.small),
                ],
              ),
            ),
          ),
        ),
        KeyedSubtree(
          key: ValueKey(stage),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, a) in here.indexed)
                Reveal(
                  key: ValueKey(a.id),
                  order: _arriving == a.id ? 0 : i,
                  child: ApplicantCard(
                    a,
                    stage: stage,
                    faceKey: _faces.putIfAbsent(a.id, GlobalKey.new),
                    leaving: _leaving[a.id] == stage && a.stage != stage,
                    arriving: _arriving == a.id,
                    onMove: (to) => unawaited(_move(a, to)),
                    onOpen: () => context.push(ApplicantPage(a.id)),
                    onGone: () => setState(() => _leaving.remove(a.id)),
                  ),
                ),
              if (here.isEmpty)
                EmptyState(
                  title: stage.emptyTitle,
                  message: stage.emptyMessage,
                  compact: true,
                  moment: 1.25,
                )
              else if (stage.next != null)
                const _PushHint(),
            ],
          ),
        ),
      ],
    );
  }
}

/// Says which class someone was given, with the way to their profile.
class _Joined extends StatelessWidget {
  const _Joined(this.applicantId);

  final String? applicantId;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final a = context
        .watch<AdmissionsStore>()
        .applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    final student = a == null ? null : studentOf(directory, a);
    return Unfold(
      open: student != null,
      child: student == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Note(
                '${student.name} is in ${student.classId}, '
                'roll number ${student.roll}.',
                icon: Symbols.school_rounded,
                tone: Tone.good,
                action: 'Open their profile',
                onAction: () =>
                    context.open(Feature.studentProfile, arg: student.id),
              ),
            ),
    );
  }
}

/// Says that the cards can be pushed.
class _PushHint extends StatelessWidget {
  const _PushHint();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Icon(Symbols.swipe_rounded, size: 20, color: context.colors.inkFaint),
        Expanded(
          child: Text(
            'Push a card to the right to move someone on, or to the left to '
            'move them back.',
            style: context.type.caption,
          ),
        ),
      ],
    ),
  );
}
