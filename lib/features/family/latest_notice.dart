import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// The newest notice for everyone or for a child's class, pinned and swinging
/// slightly.
class LatestNotice extends StatelessWidget {
  const LatestNotice(this.child, {super.key});

  final Student child;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    // One for the class of another of their children would only mislead here.
    final notices = [
      for (final n in context.watch<CommunityStore>().noticesFor(me.id))
        if (n.audience.classIds.isEmpty ||
            n.audience.classIds.contains(child.classId))
          n,
    ];
    if (notices.isEmpty) return const SizedBox.shrink();
    // Pinned ones come first in the list, but this is about what is new.
    final top = notices.reduce(
      (a, b) => b.postedAt.isAfter(a.postedAt) ? b : a,
    );
    final p = context.colors;
    final type = context.type;
    return Section(
      title: 'From the school',
      action: 'All notices',
      onAction: () => context.open(Feature.notices),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Swing(
          angle: .02,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Panel(
                onTap: () => context.open(Feature.notices, arg: top.id),
                padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(top.title, style: type.heading),
                    const SizedBox(height: 4),
                    Text(
                      top.body,
                      style: type.small,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${context.read<DirectoryStore>().nameOf(top.authorId)}, '
                      '${context.fmt.dayInline(top.postedAt)}',
                      style: type.caption,
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -7,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.canvas, width: 2.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
