import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// A column whose children fold open as they come and shut as they go, so that
/// nothing below them jumps. Every child needs a key of its own.
class FoldingColumn extends StatefulWidget {
  const FoldingColumn({super.key, required this.children});

  final List<Widget> children;

  @override
  State<FoldingColumn> createState() => _FoldingColumnState();
}

class _FoldingColumnState extends State<FoldingColumn>
    with TickerProviderStateMixin {
  late List<_Row> _rows = [
    for (final child in widget.children) _Row(child, _controller(open: true)),
  ];

  AnimationController _controller({required bool open}) => AnimationController(
    vsync: this,
    duration: Motion.base,
    value: open ? 1 : 0,
  );

  @override
  void didUpdateWidget(FoldingColumn old) {
    super.didUpdateWidget(old);
    final before = _rows;
    final known = {for (final row in before) row.key: row};
    final next = [
      for (final child in widget.children)
        switch (known[child.key!]) {
          final row? => row..child = child,
          null => _Row(child, _controller(open: context.calm)),
        },
    ];
    final here = next.toSet();
    for (final row in here) {
      row.leaving = false;
      if (!row.open.isCompleted) row.open.forward();
    }
    // Whatever has gone keeps its place, after the row it followed, until it
    // has folded away.
    for (final (i, row) in before.indexed) {
      if (here.contains(row)) continue;
      if (context.calm) {
        row.open.dispose();
        continue;
      }
      if (!row.leaving) {
        row.leaving = true;
        row.open.reverse().then((_) => _drop(row));
      }
      next.insert(i == 0 ? 0 : next.indexOf(before[i - 1]) + 1, row);
    }
    _rows = next;
  }

  void _drop(_Row row) {
    // It may have come back in the meantime.
    if (!mounted || !row.leaving) return;
    setState(() => _rows = [..._rows]..remove(row));
    row.open.dispose();
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.open.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in _rows)
        AnimatedBuilder(
          key: ValueKey(row.key),
          animation: row.open,
          child: SizedBox(
            width: double.infinity,
            child: IgnorePointer(ignoring: row.leaving, child: row.child),
          ),
          builder: (context, child) {
            final t = row.open.value;
            return ClipRect(
              clipBehavior: t < 1 ? Clip.hardEdge : Clip.none,
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: Motion.move.transform(t),
                child: Opacity(opacity: t, child: child),
              ),
            );
          },
        ),
    ],
  );
}

class _Row {
  _Row(this.child, this.open);

  Widget child;
  final AnimationController open;
  bool leaving = false;

  Key get key => child.key!;
}
