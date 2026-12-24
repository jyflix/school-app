import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'ink.dart';
import 'slip_letter.dart';
import 'slip_words.dart';

/// The part of a slip's replies that is one person's business: all of them for
/// whoever sent it and for the principal, their own for a class teacher.
@immutable
class SlipScope {
  const SlipScope._({
    required this.form,
    required this.classIds,
    required this.students,
  });

  factory SlipScope.of(BuildContext context, ConsentForm form) {
    final me = context.watch<SessionStore>().me;
    final directory = context.watch<DirectoryStore>();
    final all = me.role == Role.admin || form.createdBy == me.id;
    final classIds = all ? form.classIds : _own(directory, me, form);
    return SlipScope._(
      form: form,
      classIds: classIds,
      students: [for (final c in classIds) ...directory.studentsIn(c)],
    );
  }

  final ConsentForm form;

  /// The classes shown.
  final List<String> classIds;

  /// Everyone it asks about.
  final List<Student> students;

  static bool canSee(DirectoryStore directory, Person me, ConsentForm form) =>
      me.role == Role.admin ||
      form.createdBy == me.id ||
      _own(directory, me, form).isNotEmpty;

  /// The classes on a slip that someone is the class teacher of.
  static List<String> _own(
    DirectoryStore directory,
    Person me,
    ConsentForm form,
  ) => [
    for (final c in directory.homeroomsOf(me.id))
      if (form.classIds.contains(c.id)) c.id,
  ];

  List<Student> withReply(SlipReply reply) => [
    for (final s in students)
      if (switch (form.answerFor(s.id)?.agreed) {
            null => SlipReply.waiting,
            true => SlipReply.agreed,
            false => SlipReply.declined,
          } ==
          reply)
        s,
  ];

  String get classes {
    final words = classesInWords(classIds);
    return words[0].toUpperCase() + words.substring(1);
  }
}

/// How the replies to a slip divide.
enum SlipReply { waiting, agreed, declined }

/// Agreed, declined and waiting, as parts of one bar.
class RepliesBar extends StatelessWidget {
  const RepliesBar(this.scope, {super.key});

  final SlipScope scope;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    double count(SlipReply r) => scope.withReply(r).length.toDouble();
    return ShareBar(
      format: (v) => '${v.round()}',
      parts: [
        (
          name: 'Agreed',
          value: count(SlipReply.agreed),
          color: p.good,
          icon: Symbols.check_rounded,
        ),
        (
          name: 'Declined',
          value: count(SlipReply.declined),
          color: p.bad,
          icon: Symbols.close_rounded,
        ),
        (
          name: 'Waiting',
          value: count(SlipReply.waiting),
          color: p.inkFaint,
          icon: Symbols.hourglass_empty_rounded,
        ),
      ],
    );
  }
}

/// One slip and who has answered it.
class SlipReplies extends StatefulWidget {
  const SlipReplies(this.formId, {super.key});

  final String formId;

  @override
  State<SlipReplies> createState() => _SlipRepliesState();
}

class _SlipRepliesState extends State<SlipReplies> {
  SlipReply? _picked;

  static const _views = [
    (SlipReply.waiting, 'Waiting'),
    (SlipReply.agreed, 'Agreed'),
    (SlipReply.declined, 'Declined'),
  ];

  /// Turned on by reminding, so nobody is reminded twice in one visit.
  bool _reminded = false;

  void _remind(SlipScope scope) {
    context.read<FamilyStore>().remind(widget.formId, classIds: scope.classIds);
    Haptic.success(context);
    setState(() => _reminded = true);
  }

  @override
  Widget build(BuildContext context) {
    final form = context.watch<FamilyStore>().form(widget.formId);
    if (form == null) {
      return const GonePage(
        Feature.consents,
        title: 'That slip is gone',
        message: 'Your other slips are under Permission slips.',
      );
    }
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final directory = context.watch<DirectoryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final scope = SlipScope.of(context, form);
    final waiting = scope.withReply(SlipReply.waiting);
    final view =
        _picked ?? (waiting.isEmpty ? SlipReply.agreed : SlipReply.waiting);
    final shown = scope.withReply(view);
    final parents = {for (final s in waiting) ...s.guardianIds}.length;
    final closed = form.dueOn.isBefore(today);

    return PageFrame(
      title: form.title,
      subtitle:
          '${scope.classes}, ${closed ? 'closed' : 'open until'} '
          '${fmt.weekday(form.dueOn)}',
      slivers: [
        PageFrame.gutter(
          context,
          sliver: SliverList.separated(
            itemCount: shown.length,
            separatorBuilder: (_, _) =>
                Divider(height: 1, thickness: 1, indent: 58, color: p.line),
            itemBuilder: (context, i) {
              final s = shown[i];
              final answer = form.answerFor(s.id);
              final parent = directory.guardiansOf(s.id).firstOrNull;
              if (answer == null) {
                return PersonTile(
                  s,
                  subtitle:
                      '${s.classId}, ${parent?.name ?? 'no parent listed'}',
                  trailing: parent == null
                      ? const SizedBox.shrink()
                      : RoundButton(
                          icon: Symbols.chat_bubble_rounded,
                          label: 'Message ${parent.name}',
                          color: p.accent,
                          onTap: () => chatWith(context, parent.id),
                        ),
                );
              }
              return PersonTile(
                s,
                subtitle:
                    '${s.classId}, ${directory.nameOf(answer.signedBy)}, '
                    '${fmt.shortDate(answer.signedAt)}',
                trailing: SizedBox(
                  width: 74,
                  child: Signature(strokesOf(answer.signature), width: 1.3),
                ),
              );
            },
          ),
        ),
        PageFrame.gutter(
          context,
          sliver: SliverToBoxAdapter(
            child: Section(title: 'The slip', child: SlipLetter(form)),
          ),
        ),
      ],
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 22),
          child: RepliesBar(scope),
        ),
        // Three words side by side do not fit once text is large.
        if (context.largeText)
          Choices(
            wrap: true,
            options: _views,
            value: view,
            onChanged: (v) => setState(() => _picked = v),
          )
        else
          Segments(
            options: _views,
            value: view,
            onChanged: (v) => setState(() => _picked = v),
          ),
        Resize(
          child: view != SlipReply.waiting || waiting.isEmpty
              ? const SizedBox(width: double.infinity, height: 8)
              : Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 6),
                  child: closed
                      ? Text(
                          'This slip is closed, so these families can no '
                          'longer answer here.',
                          style: type.small,
                        )
                      : Swap(
                          value: _reminded,
                          alignment: Alignment.center,
                          child: _reminded
                              ? SizedBox(
                                  height: 52,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      DrawnTick(size: 24, color: p.goodText),
                                      const SizedBox(width: 10),
                                      Flexible(
                                        child: Text(
                                          'Reminded '
                                          '${Fmt.count(parents, 'parent')} '
                                          'just now',
                                          style: type.body,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : AppButton(
                                  'Remind ${Fmt.count(parents, 'parent')}',
                                  wide: true,
                                  icon: Symbols.notifications_active_rounded,
                                  onPressed: () => _remind(scope),
                                ),
                        ),
                ),
        ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              switch (view) {
                SlipReply.waiting => 'Everyone has answered.',
                SlipReply.agreed => 'Nobody has agreed yet.',
                SlipReply.declined => 'Nobody has said no.',
              },
              textAlign: TextAlign.center,
              style: type.body.copyWith(color: p.inkSoft),
            ),
          ),
      ],
    );
  }
}
