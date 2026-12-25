import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// How one book looks: its cloth, its size and its print. Worked out from the
/// book itself, so it is the same on every shelf, cover and phone.
@immutable
class BookLook {
  const BookLook._({
    required this.cloth,
    required this.foil,
    required this.pop,
    required this.spineHeight,
    required this.thickness,
    required this.titleSize,
    required this.bands,
    required this.variant,
  });

  /// The look for a page in light or dark mode.
  factory BookLook.of(Book book, {required bool dark}) {
    final key = '${book.id}/${book.title}/${book.pages}';
    final look = _cache.putIfAbsent(key, () {
      final (cloth, foil, pop) =
          _cloths[stableHash('$_clothSalt/${book.id}') % _cloths.length];
      final height = (shelf * (.85 + stableUnit('tall/${book.id}') * .15))
          .roundToDouble();
      final (size, lines) = _fitTitle(book.title, height);
      // Long books are thick, and a long title needs room for its lines. Never
      // thinner than a fingertip, since the spine is a button.
      final forPages = 44 + (book.pages.clamp(80, 560) - 80) / 480 * 16;
      return BookLook._(
        cloth: cloth,
        foil: foil,
        pop: pop,
        spineHeight: height,
        thickness: (lines + 13 > forPages ? lines + 13 : forPages)
            .roundToDouble(),
        titleSize: size,
        bands: stableHash('bands/${book.id}') % 4,
        variant: stableHash('$_printSalt/${book.id}') % 2,
      );
    });
    return dark ? look._dimmed() : look;
  }

  static final _cache = <String, BookLook>{};

  // Of many tried, these two give neighbours on the shelf different cloth and
  // different pictures most often.
  static const _clothSalt = 'cloth2249';
  static const _printSalt = 'print3869';

  /// Room for the tallest book on a shelf.
  static const shelf = 166.0;

  /// The shape of every front cover: height over width.
  static const coverRatio = 1.5;

  /// Space the spine keeps clear above and below its title.
  static const spineTop = 15.0;
  static const spineFoot = 31.0;

  static const spineTitle = TextStyle(
    fontFamily: AppType.headFont,
    fontFamilyFallback: [AppType.bodyFont],
    fontSize: 14,
    height: 1.08,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  // Cloth, foil for the lettering, and a third colour for the picture. Lettering
  // passes AA on its cloth in both modes. None is the sun's yellow.
  static const _cloths = <(Color, Color, Color)>[
    (Color(0xFF1E6B52), Color(0xFFF6E7C1), Color(0xFFE59B3B)), // bottle
    (Color(0xFFA83A2B), Color(0xFFFCE9CF), Color(0xFFF0B25A)), // brick
    (Color(0xFF24407A), Color(0xFFF4DFA6), Color(0xFF7FB0E8)), // navy
    (Color(0xFFC98A22), Color(0xFF241606), Color(0xFF8E2F20)), // ochre
    (Color(0xFF6A2E5E), Color(0xFFF7D6DF), Color(0xFFE59B3B)), // plum
    (Color(0xFF156F75), Color(0xFFE9F6EE), Color(0xFFF2A65A)), // teal
    (Color(0xFF2C6FAE), Color(0xFFFFF6E0), Color(0xFF14304F)), // sky
    (Color(0xFFB04C2B), Color(0xFFFFEBD6), Color(0xFFF3B98A)), // terracotta
    (Color(0xFF5F6E2C), Color(0xFFF5EFC8), Color(0xFFE4B04A)), // olive
    (Color(0xFFB83D5C), Color(0xFFFFEEF0), Color(0xFFF6B7C0)), // rose
    (Color(0xFF46566B), Color(0xFFEDF2F7), Color(0xFFE59B3B)), // slate
    (Color(0xFFEBDDBD), Color(0xFF6E3324), Color(0xFF2F6F62)), // linen
  ];

  static const _night = Color(0xFF0B0D14);

  final Color cloth;
  final Color foil;
  final Color pop;

  /// Size on the shelf, in logical pixels.
  final double spineHeight;
  final double thickness;

  /// Size of the lettering on the spine.
  final double titleSize;

  /// Which of four sets of bands the spine wears.
  final int bands;

  /// Which of two pictures its genre gets.
  final int variant;

  /// The same cloth in its own shadow, for hinges and edges.
  Color get shade => Color.lerp(cloth, _night, .24)!;

  /// Halfway between cloth and foil, for things further back in the picture.
  Color get mist => Color.lerp(cloth, foil, .26)!;

  /// The largest lettering that fits a title on three lines, and how much width
  /// those lines take.
  static (double, double) _fitTitle(String title, double height) {
    var taken = 0.0;
    for (final size in const [14.0, 13.0, 12.0]) {
      final painter = TextPainter(
        text: TextSpan(
          text: title,
          style: spineTitle.copyWith(fontSize: size),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 3,
      )..layout(maxWidth: height - spineTop - spineFoot);
      final fits = !painter.didExceedMaxLines;
      taken = painter.height;
      painter.dispose();
      if (fits) return (size, taken);
    }
    return (12, taken);
  }

  BookLook _dimmed() => BookLook._(
    cloth: Color.lerp(cloth, _night, .13)!,
    foil: Color.lerp(foil, _night, .06)!,
    pop: Color.lerp(pop, _night, .1)!,
    spineHeight: spineHeight,
    thickness: thickness,
    titleSize: titleSize,
    bands: bands,
    variant: variant,
  );
}

/// The book under an id, or null when the library has no such book.
extension FindBook on LibraryStore {
  Book? find(String? id) => books.where((b) => b.id == id).firstOrNull;
}

/// Book looks for the current brightness.
extension BookLookContext on BuildContext {
  BookLook lookOf(Book book) => BookLook.of(book, dark: colors.isDark);
}
