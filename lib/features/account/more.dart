import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'account_sheet.dart';

/// Everything that is not a tab, grouped, with one search box for the lot.
class MorePage extends StatefulWidget {
  const MorePage({super.key});

  @override
  State<MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<MorePage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final role = context.watch<SessionStore>().role;
    final tabs = Feature.tabsFor(role);
    final mine = [
      for (final f in Feature.values)
        if (f.roles.contains(role) && f != Feature.more) f,
    ];
    final q = _query.trim().toLowerCase();
    return PageFrame(
      title: 'More',
      pinned: SearchField(
        hint: 'Search features and people',
        onChanged: (v) => setState(() => _query = v),
      ),
      children: [
        if (q.isEmpty) ...[
          for (final group in FeatureGroup.values)
            if (mine
                    .where((f) => f.group == group && !tabs.contains(f))
                    .toList()
                case final list when list.isNotEmpty)
              Section(
                title: group.title,
                top: group == FeatureGroup.day ? 6 : 26,
                child: _FeatureGrid(list),
              ),
          const SizedBox(height: 26),
          const RoleStrip(),
          const SizedBox(height: 22),
          AppButton(
            'Sign out',
            wide: true,
            kind: ButtonKind.soft,
            icon: Symbols.logout_rounded,
            onPressed: () => signOut(context),
          ),
        ] else
          _results(q, mine),
      ],
    );
  }

  Widget _features(List<Feature> list) => Rows(
    indent: 54,
    children: [
      for (final f in list)
        RowTile(
          leading: IconMark(f.icon, quiet: true, size: 40),
          title: f.title,
          padding: const EdgeInsets.symmetric(vertical: 8),
          trailing: switch (_waiting(context, f)) {
            (:final count, :final word) => Tag(
              '$count $word',
              tone: Tone.accent,
            ),
            null => null,
          },
          onTap: () => context.open(f),
        ),
    ],
  );

  Widget _results(String q, List<Feature> mine) {
    final starts = <Feature>[];
    final contains = <Feature>[];
    for (final f in mine) {
      final title = f.title.toLowerCase();
      if (title.startsWith(q)) {
        starts.add(f);
      } else if (title.contains(q) || f.words.contains(q)) {
        contains.add(f);
      }
    }
    final features = [...starts, ...contains];
    final people = q.length < 2
        ? const <Person>[]
        : context
              .read<DirectoryStore>()
              .search(q)
              .where((p) => canFind(context.read<SessionStore>().me, p))
              .take(8)
              .toList();
    if (features.isEmpty && people.isEmpty) {
      return const EmptyState(
        title: 'No matches',
        message: 'Try a shorter word, or someone\u2019s first name.',
        moment: 1.25,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (features.isNotEmpty) _features(features),
        if (people.isNotEmpty)
          Section(
            title: 'People',
            child: Rows(
              indent: 58,
              children: [
                for (final person in people)
                  PersonTile(
                    person,
                    onTap: () =>
                        context.open(Feature.directory, arg: person.id),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Features as a grid of icons, like a phone's home screen.
class _FeatureGrid extends StatelessWidget {
  const _FeatureGrid(this.features);

  final List<Feature> features;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final across = (box.maxWidth / (82 * scale)).floor().clamp(2, 6);
      final width = box.maxWidth / across;
      return Wrap(
        runSpacing: 14,
        children: [
          for (final (i, f) in features.indexed)
            SizedBox(
              width: width,
              child: Reveal(order: i, scale: .7, child: _FeatureButton(f)),
            ),
        ],
      );
    },
  );
}

class _FeatureButton extends StatelessWidget {
  const _FeatureButton(this.feature);

  final Feature feature;

  @override
  Widget build(BuildContext context) {
    final waiting = _waiting(context, feature);
    return Pressable(
      onTap: () => context.open(feature),
      label: waiting == null
          ? feature.title
          : '${feature.title}, ${waiting.count} ${waiting.word}',
      excludeChildSemantics: true,
      dip: .9,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconMark(feature.icon, quiet: true, size: 56),
              if (waiting != null)
                PositionedDirectional(
                  top: -5,
                  end: -5,
                  child: CountDot(waiting.count),
                ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            feature.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.caption.copyWith(
              color: context.colors.ink,
              fontSize: 13.5,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// A count of what is waiting in a feature, when there is one worth showing.
({int count, String word})? _waiting(BuildContext context, Feature feature) {
  final session = context.watch<SessionStore>();
  final me = session.me;
  final student = me.role.isStaff ? null : session.focusStudent.id;
  final (int n, String word) = switch (feature) {
    Feature.homework when student != null => (
      context.watch<HomeworkStore>().openFor(student).length,
      'to do',
    ),
    Feature.notices => (
      context.watch<CommunityStore>().unreadNotices(me.id),
      'new',
    ),
    Feature.inbox => (context.watch<InboxStore>().unread(me.id), 'new'),
    Feature.consents when me.role == Role.parent => (
      // The page behind it is about all of their children.
      context
          .watch<DirectoryStore>()
          .childrenOf(me.id)
          .expand((c) => context.watch<FamilyStore>().unsigned(c.id))
          .length,
      'to sign',
    ),
    Feature.approvals => (
      context.watch<LeaveStore>().pendingFor(me.id).length,
      'waiting',
    ),
    Feature.overdue => (context.watch<LibraryStore>().overdue.length, 'late'),
    Feature.helpdesk when me.role == Role.admin || me.role == Role.frontDesk =>
      (context.watch<FrontDeskStore>().openTickets, 'open'),
    Feature.questions when me.role == Role.teacher => (
      context
          .watch<LearningStore>()
          .doubts(teacherId: me.id)
          .where((d) => !d.isAnswered)
          .length,
      'waiting',
    ),
    Feature.planner => (
      context
          .watch<LearningStore>()
          .tasksFor(me.id)
          .where((t) => !t.done)
          .length,
      'to do',
    ),
    _ => (0, ''),
  };
  return n == 0 ? null : (count: n, word: word);
}
