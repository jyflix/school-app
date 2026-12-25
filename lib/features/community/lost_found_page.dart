import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Things people have found, hanging from hooks until their owner turns up.
class LostFoundPage extends StatelessWidget {
  const LostFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<CommunityStore>().lostItems;
    final waiting = items.where((i) => i.status == LostStatus.found).length;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final wide = MediaQuery.widthOf(context) > 560;
    final columns = large ? 1 : (wide ? 3 : 2);
    return PageFrame(
      title: 'Lost and found',
      subtitle: items.isEmpty
          ? 'Everything has gone home'
          : waiting == 0
          ? 'Everything here has found its owner'
          : '${Fmt.count(waiting, 'thing')} waiting at the front desk',
      floating: FloatingAction(
        'I found something',
        icon: Symbols.add_rounded,
        onTap: () => showSheet<void>(
          context,
          title: 'What did you find?',
          message: 'Hand it in at the front desk, then add it here.',
          builder: (_) => const _FoundForm(),
        ),
      ),
      children: [
        if (items.isEmpty)
          const EmptyState(
            title: 'Nothing here',
            message: 'If you find something, add it so its owner can look.',
          ),
        for (var row = 0; row * columns < items.length; row++)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 6 : 26),
            child: _Rail(
              columns: columns,
              children: [
                for (final (i, item)
                    in items.skip(row * columns).take(columns).indexed)
                  _HangingTag(
                    item,
                    key: ValueKey(item.id),
                    order: row * columns + i,
                  ),
              ],
            ),
          ),
        const SizedBox(height: 72),
      ],
    );
  }
}

/// A rail with a peg above each thing.
class _Rail extends StatelessWidget {
  const _Rail({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 5,
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: p.tint(p.ink, .16),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            for (var i = 0; i < columns; i++)
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: i < children.length
                            ? p.accent
                            : p.tint(p.ink, .28),
                        shape: BoxShape.circle,
                      ),
                    ),
                    if (i < children.length) children[i],
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HangingTag extends StatelessWidget {
  const _HangingTag(this.item, {super.key, required this.order});

  final LostItem item;
  final int order;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final claimed = item.status == LostStatus.claimed;
    return Reveal(
      order: order,
      from: const Offset(0, -18),
      child: Swing(
        angle: order.isEven ? .07 : -.07,
        child: CustomPaint(
          painter: _StringPainter(p.inkFaint),
          child: Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Pressable(
              onTap: () => showSheet<void>(
                context,
                title: item.name,
                builder: (_) => _ItemSheet(item),
              ),
              label:
                  '${item.name}, found at ${item.place}'
                  '${claimed ? ', claimed' : ''}',
              excludeChildSemantics: true,
              child: CustomPaint(
                painter: _TagPainter(paper: p.surface, hole: p.canvas),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 38, 14, 16),
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedOpacity(
                        opacity: claimed ? .7 : 1,
                        duration: context.motion(Motion.slow),
                        child: Column(
                          children: [
                            Icon(
                              iconFor(item.name),
                              size: 46,
                              fill: 1,
                              color: claimed ? p.tint(p.ink, .16) : p.accent,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              item.name,
                              textAlign: TextAlign.center,
                              style: type.row,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${item.place}, '
                              '${context.fmt.dayInline(item.foundOn)}',
                              textAlign: TextAlign.center,
                              style: type.caption,
                            ),
                          ],
                        ),
                      ),
                      if (claimed)
                        Positioned(
                          top: 6,
                          child: Stamp(
                            'CLAIMED',
                            size: 17,
                            angle: order.isEven ? -.16 : .12,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A picture for a found thing, guessed from what someone called it.
IconData iconFor(String name) {
  final n = name.toLowerCase();
  for (final (words, icon) in const [
    ('bottle flask cup', Symbols.water_bottle_rounded),
    (
      'hoodie jumper sweater jacket coat shirt cardigan blazer',
      Symbols.apparel_rounded,
    ),
    ('calculator', Symbols.calculate_rounded),
    ('key', Symbols.key_rounded),
    ('glove mitten', Symbols.back_hand_rounded),
    ('book notebook diary planner', Symbols.menu_book_rounded),
    ('headphone earbud airpod', Symbols.headphones_rounded),
    ('bag backpack rucksack case', Symbols.backpack_rounded),
    ('umbrella', Symbols.umbrella_rounded),
    ('glasses goggles', Symbols.eyeglasses_rounded),
    ('watch', Symbols.watch_rounded),
    ('ball', Symbols.sports_basketball_rounded),
    ('phone', Symbols.smartphone_rounded),
    ('pen pencil ruler', Symbols.edit_rounded),
    ('lunch box', Symbols.lunch_dining_rounded),
  ]) {
    if (words.split(' ').any(n.contains)) return icon;
  }
  return Symbols.category_rounded;
}

/// The loop of string from the peg to the hole in the tag.
class _StringPainter extends CustomPainter {
  _StringPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    canvas.drawPath(
      Path()
        ..moveTo(x, -8)
        ..lineTo(x - 4, 38)
        ..lineTo(x + 4, 38)
        ..close(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_StringPainter old) => old.color != color;
}

/// A luggage label: corners cut off at the top, and a hole for the string.
class _TagPainter extends CustomPainter {
  _TagPainter({required this.paper, required this.hole});

  final Color paper;
  final Color hole;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    const cut = 26.0, r = 14.0;
    canvas
      ..drawPath(
        Path()
          ..moveTo(cut, 0)
          ..lineTo(w - cut, 0)
          ..lineTo(w, cut)
          ..lineTo(w, h - r)
          ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
          ..lineTo(r, h)
          ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
          ..lineTo(0, cut)
          ..close(),
        Paint()..color = paper,
      )
      ..drawCircle(Offset(w / 2, 17), 7, Paint()..color = hole);
  }

  @override
  bool shouldRepaint(_TagPainter old) => old.paper != paper || old.hole != hole;
}

class _ItemSheet extends StatelessWidget {
  const _ItemSheet(this.opened);

  /// The thing as it was when the sheet opened. Still shown while the sheet
  /// closes after it was handed over.
  final LostItem opened;

  @override
  Widget build(BuildContext context) {
    final community = context.watch<CommunityStore>();
    final me = context.read<SessionStore>().me;
    final directory = context.read<DirectoryStore>();
    final item =
        community.lostItems.where((i) => i.id == opened.id).firstOrNull ??
        opened;
    final claimed = item.status == LostStatus.claimed;
    final own = item.claimedBy == me.id;
    final staff = me is Staff;
    // The front desk keeps the things and gives them out.
    final keeper = me.role == Role.frontDesk;
    void close(String said, {VoidCallback? undo}) {
      Navigator.pop(context);
      Haptic.success(context);
      Toast.show(
        context,
        said,
        action: undo == null ? null : 'Undo',
        onAction: undo,
      );
    }

    void putBack() {
      community.putBack(item.id, by: me.id);
      close('${item.name} is back on the rail');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (item.details.isNotEmpty) ...[
          Text(item.details, style: context.type.body),
          const SizedBox(height: 14),
        ],
        Facts([
          ('Found at', item.place),
          ('Found on', context.fmt.dayTime(item.foundOn)),
          if (claimed)
            (
              'Claimed by',
              own
                  ? 'You'
                  : staff
                  ? directory.nameOf(item.claimedBy)
                  : 'Its owner',
            ),
        ]),
        const SizedBox(height: 20),
        if (keeper) ...[
          AppButton(
            'Handed over',
            wide: true,
            onPressed: () {
              community.handOver(item.id);
              close(
                '${item.name} is off the rail',
                undo: () => community.undoHandOver(item),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        if (claimed && keeper)
          AppButton(
            own ? 'It is not mine after all' : 'Not theirs, put it back',
            wide: true,
            kind: ButtonKind.soft,
            onPressed: putBack,
          )
        else if (own) ...[
          const Note('Collect it from the front desk.'),
          const SizedBox(height: 10),
          AppButton(
            'It is not mine after all',
            wide: true,
            kind: ButtonKind.plain,
            onPressed: () async {
              final yes = await confirm(
                context,
                title: 'Put it back?',
                message:
                    'It hangs on the rail again, where its owner can find it. '
                    'The front desk will know.',
                action: 'Put it back',
              );
              if (yes && context.mounted) putBack();
            },
          ),
        ] else if (claimed)
          const Note('If this is yours after all, ask at the front desk.')
        else
          AppButton(
            'This is mine',
            wide: true,
            kind: keeper ? ButtonKind.soft : ButtonKind.primary,
            onPressed: () {
              community.claim(item.id, me.id);
              close(
                keeper
                    ? 'Marked as yours'
                    : 'The front desk will keep it for you',
                undo: () => community.putBack(item.id, by: me.id),
              );
            },
          ),
      ],
    );
  }
}

class _FoundForm extends StatefulWidget {
  const _FoundForm();

  @override
  State<_FoundForm> createState() => _FoundFormState();
}

class _FoundFormState extends State<_FoundForm> {
  final _name = TextEditingController();
  final _place = TextEditingController();
  final _details = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _place.dispose();
    _details.dispose();
    super.dispose();
  }

  void _save() {
    setState(() => _tried = true);
    final name = _name.text.trim(), place = _place.text.trim();
    if (name.isEmpty || place.isEmpty) {
      Haptic.warn(context);
      return;
    }
    context.read<CommunityStore>().reportFound(
      name: name,
      place: place,
      by: context.read<SessionStore>().me.id,
      details: _details.text.trim(),
    );
    Haptic.success(context);
    Toast.show(context, 'Thank you. Its owner can find it now.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => KeepWriting(
    fields: [_name, _place, _details],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        AppField(
          label: 'What is it?',
          controller: _name,
          hint: 'Red umbrella',
          maxLength: 40,
          error: _tried && _name.text.trim().isEmpty
              ? 'Say what you found.'
              : null,
          onChanged: (_) => setState(() {}),
        ),
        AppField(
          label: 'Where was it?',
          controller: _place,
          hint: 'By the bike racks',
          maxLength: 40,
          error: _tried && _place.text.trim().isEmpty
              ? 'Say where you found it.'
              : null,
          onChanged: (_) => setState(() {}),
        ),
        AppField(
          label: 'Anything that helps its owner know it? (optional)',
          controller: _details,
          lines: 2,
          maxLength: 140,
        ),
        AppButton('Hang it up', wide: true, onPressed: _save),
      ],
    ),
  );
}
