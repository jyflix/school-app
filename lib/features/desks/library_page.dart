import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import 'borrowed_shelf.dart';
import 'catalogue.dart';
import 'desk_rows.dart';

/// The library for people who read: what they have out, then every shelf.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  String _query = '';
  BookPick _pick = everyBook;

  /// Null until someone chooses; large text starts with the list.
  bool? _asList;

  @override
  Widget build(BuildContext context) {
    final asList = _asList ?? hasLargeText(context);
    final searching = _query.trim().isNotEmpty;
    final side = PageFrame.margin(context);
    return PageFrame(
      title: Feature.library.title,
      actions: [
        ListToggle(
          asList: asList,
          onChanged: (v) => setState(() => _asList = v),
        ),
      ],
      pinned: SearchField(
        hint: 'Search title or author',
        onChanged: (v) => setState(() => _query = v),
      ),
      slivers: [
        // While searching, what was found comes first.
        if (!searching) ...[
          const SliverToBoxAdapter(child: BorrowedShelf()),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(side, 30, side, 12),
              child: Semantics(
                headingLevel: 2,
                child: Text('On the shelves', style: context.type.title),
              ),
            ),
          ),
        ],
        ...catalogue(
          context,
          query: _query,
          pick: _pick,
          onPick: (p) => setState(() => _pick = p),
          asList: asList,
          place: 'library',
        ),
      ],
    );
  }
}
