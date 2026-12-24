import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';
import 'dish_pen.dart';

/// A dish drawn from the side, standing on its base, so it can sit on a counter
/// or a tray.
class DishArt extends StatelessWidget {
  const DishArt(this.dish, {super.key, this.width = 84});

  final Dish dish;
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * .8),
      painter: _DishPainter(dish),
    ),
  );
}

/// The food itself. Chosen from words in a dish's name, so a new menu gets
/// sensible pictures, and by kind when no word fits.
enum _Food {
  pasta('pasta|spaghetti|macaroni'),
  noodles('noodle|satay|ramen'),
  rice('rice|chicken|curry|biryani'),
  dal('dal|lentil|flatbread|stew|chilli'),
  tacos('taco|wrap|burrito'),
  fish('fish|salmon|tuna'),
  pizza('pizza|margherita|slice'),
  soup('soup|broth'),
  salad('salad|greens|slaw'),
  corn('corn'),
  water('water'),
  juice('juice|squash|lemonade|smoothie'),
  milk('milk|shake'),
  fruit('fruit|berr|melon|apple'),
  yogurt('yogurt|yoghurt|custard|pudding'),
  brownie('brownie|cake|flapjack|bar'),
  bun('bun|muffin|scone|cookie|roll');

  const _Food(this.words);

  final String words;

  static _Food of(Dish dish) {
    final name = dish.name.toLowerCase();
    for (final f in values) {
      if (RegExp(f.words).hasMatch(name)) return f;
    }
    final any = switch (dish.kind) {
      DishKind.main => const [rice, dal, pasta],
      DishKind.side => const [soup, salad],
      DishKind.drink => const [juice, water],
      DishKind.treat => const [bun, yogurt, fruit],
    };
    return any[stableHash(dish.id) % any.length];
  }
}

const _leaf = Color(0xFF4F9D4A);
const _leafDark = Color(0xFF357A38);
const _bowls = [
  Color(0xFF3F7CB5),
  Color(0xFFCF5F3C),
  Color(0xFF3E8E77),
  Color(0xFF8A64B4),
];

typedef _At = (double, double);

class _DishPainter extends CustomPainter {
  const _DishPainter(this.dish);

  final Dish dish;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100);
    _draw(DishPen(canvas));
    canvas.restore();
  }

  void _draw(DishPen pen) {
    // The same dish always comes in the same bowl.
    final bowl = _bowls[stableHash(dish.id) % _bowls.length];
    switch (_Food.of(dish)) {
      case _Food.pasta:
        pen.mound(const Color(0xFFF2C14B), top: 22);
        pen.strands(const Color(0xFFD69A22));
        pen.oval(50, 26, 32, 13, const Color(0xFFD8432F));
        pen.oval(45, 21, 11, 6, _leaf, turn: -.5);
        pen.oval(55, 21, 11, 6, _leafDark, turn: .5);
        pen.bowl(bowl);
      case _Food.noodles:
        pen.stick(62, 34, 84, 2, const Color(0xFFB7844C));
        pen.oval(73, 18, 15, 11, const Color(0xFF9A5A2C), turn: -.95);
        pen.oval(81, 8, 12, 9, const Color(0xFFB56D37), turn: -.95);
        pen.mound(const Color(0xFFDDA45C), top: 24);
        pen.strands(const Color(0xFFB97B33));
        pen.oval(36, 28, 7, 5, const Color(0xFFF3DDB3));
        pen.oval(47, 24, 7, 5, const Color(0xFFF3DDB3));
        pen.oval(28, 34, 12, 5, _leaf, turn: -.4);
        pen.bowl(bowl);
      case _Food.rice:
        pen.dome(34, 66, 23, 27, const Color(0xFFF7F1E1));
        for (final (x, y) in const <_At>[
          (26, 52),
          (34, 46),
          (42, 54),
          (33, 58),
        ]) {
          pen.oval(x, y, 5, 2.4, const Color(0xFFDCCFAE), turn: x * .3);
        }
        pen.dome(68, 66, 18, 20, const Color(0xFFD98A35));
        pen.dome(74, 66, 13, 12, const Color(0xFFBF6E22));
        pen.dome(53, 64, 9, 9, const Color(0xFFF6D648));
        pen.plate();
      case _Food.dal:
        pen.turned(72, 34, .5, () {
          pen.dome(0, 8, 22, 30, const Color(0xFFE3B778));
          for (final (x, y) in const <_At>[
            (-8, -4),
            (4, -12),
            (7, 0),
            (-2, 2),
          ]) {
            pen.oval(x, y, 5, 3, const Color(0xFFB9803F));
          }
        });
        pen.oval(46, 43, 64, 17, const Color(0xFFEBAE2E));
        pen.oval(38, 41, 9, 3.4, const Color(0xFFFBE3A6));
        pen.oval(52, 40, 8, 4, _leaf, turn: .4);
        pen.bowl(bowl);
      case _Food.tacos:
        for (final x in const [32.0, 63.0]) {
          pen.dome(x + 3, 64, 23, 32, const Color(0xFFD99A2B));
          for (var i = 0; i < 5; i++) {
            final a = math.pi + math.pi * (i + 1) / 6;
            pen.oval(
              x + 2 + math.cos(a) * 21,
              62 + math.sin(a) * 30,
              12,
              9,
              i.isEven ? _leaf : const Color(0xFFD8432F),
            );
          }
          pen.dome(x, 67, 23, 31, const Color(0xFFF3C24E));
          pen.oval(x - 8, 54, 4, 3, const Color(0xFFD99A2B));
          pen.oval(x + 6, 48, 4, 3, const Color(0xFFD99A2B));
        }
        pen.plate();
      case _Food.fish:
        for (final (x, y) in const <_At>[(66, 58), (77, 61), (71, 50)]) {
          pen.box(x, y, 15, 9, const Color(0xFFE9B44C), r: 4);
        }
        pen.shape(
          Path()
            ..moveTo(11, 59)
            ..quadraticBezierTo(22, 39, 44, 47)
            ..lineTo(58, 38)
            ..quadraticBezierTo(54, 50, 58, 64)
            ..lineTo(44, 60)
            ..quadraticBezierTo(26, 74, 11, 59),
          const Color(0xFF6E9DB8),
        );
        pen.stroke(
          Path()
            ..moveTo(26, 47)
            ..quadraticBezierTo(32, 56, 26, 65),
          const Color(0xFF4B7A97),
          2.4,
        );
        pen.oval(19, 55, 4, 4, const Color(0xFF16323F));
        pen.dome(60, 65, 8, 8, const Color(0xFFF6D648));
        pen.plate();
      case _Food.pizza:
        pen.turned(50, 40, -.12, () {
          pen.shape(
            Path()
              ..moveTo(-34, -18)
              ..lineTo(34, -18)
              ..lineTo(3, 31)
              ..quadraticBezierTo(0, 34, -3, 31)
              ..close(),
            const Color(0xFFF4C44F),
          );
          pen.box(0, -21, 76, 12, const Color(0xFFC98336), r: 6);
          for (final (x, y) in const <_At>[(-15, -5), (13, -6), (0, 11)]) {
            pen.oval(x, y, 14, 14, const Color(0xFFD8432F));
          }
          pen.oval(-1, -5, 11, 6, _leaf, turn: .5);
        });
        pen.plate();
      case _Food.soup:
        pen.stick(62, 42, 86, 8, const Color(0xFF8FA3B8), width: 4.4);
        pen.oval(50, 43, 68, 18, const Color(0xFFE07B32));
        pen.oval(38, 42, 9, 5, const Color(0xFFF7B267));
        pen.oval(54, 45, 8, 4.4, _leaf, turn: .3);
        pen.oval(62, 40, 7, 4, const Color(0xFFF4D35E));
        for (final x in const [34.0, 48.0]) {
          pen.stroke(
            Path()
              ..moveTo(x, 28)
              ..cubicTo(x - 6, 22, x + 6, 17, x, 9),
            DishPen.steam,
            3,
          );
        }
        pen.bowl(bowl);
      case _Food.salad:
        for (final (x, y, r, dark) in const <(double, double, double, bool)>[
          (28, 38, 13, false),
          (72, 38, 13, true),
          (41, 29, 14, true),
          (60, 28, 14, false),
          (50, 38, 14, false),
        ]) {
          pen.oval(x, y, r * 2, r * 1.8, dark ? _leafDark : _leaf);
        }
        pen.oval(35, 31, 13, 13, const Color(0xFFD8432F));
        pen.oval(66, 33, 11, 11, const Color(0xFFD8432F));
        pen.oval(52, 24, 14, 11, const Color(0xFFCDE6A5));
        pen.oval(52, 24, 8, 6, const Color(0xFFA9CF78));
        pen.bowl(bowl);
      case _Food.corn:
        pen.turned(50, 52, -.1, () {
          pen.box(4, 0, 68, 26, const Color(0xFFF2BF33), r: 13);
          for (var row = 0; row < 3; row++) {
            for (var i = 0; i < 8; i++) {
              final x = -20 + i * 7.4 + (row.isOdd ? 3 : 0);
              pen.oval(x, -8 + row * 8, 5, 5, const Color(0xFFFAD85E));
            }
          }
          pen.oval(-30, -4, 30, 13, _leaf, turn: .35);
          pen.oval(-30, 7, 30, 13, _leafDark, turn: -.3);
        });
        pen.plate();
      case _Food.water:
        pen.tumbler(const Color(0xFF7CC4E8), level: 30);
        pen.box(44, 42, 11, 11, const Color(0xFFD5EEFA), r: 3, turn: .3);
        pen.box(56, 38, 10, 10, const Color(0xFFD5EEFA), r: 3, turn: -.25);
      case _Food.juice:
        pen.stick(54, 58, 64, 4, const Color(0xFFD8432F), width: 4);
        pen.tumbler(const Color(0xFFF39A2D), level: 30);
        pen.oval(33, 22, 22, 22, const Color(0xFFE9801C));
        pen.oval(33, 22, 16, 16, const Color(0xFFFBC46B));
        for (var i = 0; i < 3; i++) {
          final d = Offset.fromDirection(i * math.pi / 3 + .3, 8);
          pen.stick(
            33 - d.dx,
            22 - d.dy,
            33 + d.dx,
            22 + d.dy,
            const Color(0xFFE9801C),
            width: 1.6,
          );
        }
      case _Food.milk:
        pen.shape(
          Path()
            ..moveTo(34, 78)
            ..lineTo(34, 40)
            ..quadraticBezierTo(41, 32, 41, 24)
            ..lineTo(41, 16)
            ..lineTo(59, 16)
            ..lineTo(59, 24)
            ..quadraticBezierTo(59, 32, 66, 40)
            ..lineTo(66, 78)
            ..close(),
          const Color(0xFFEDE6D3),
        );
        pen.box(50, 14, 23, 9, const Color(0xFF3F7CB5), r: 3);
        pen.box(50, 58, 32, 16, const Color(0xFF3F7CB5), r: 0);
        pen.oval(50, 58, 9, 9, const Color(0xFFEDE6D3));
      case _Food.fruit:
        for (final (x, y, color) in const <(double, double, Color)>[
          (39, 30, Color(0xFFD8432F)),
          (61, 30, Color(0xFF7B4BA0)),
          (50, 23, Color(0xFFF39A2D)),
          (50, 35, Color(0xFF8CC152)),
        ]) {
          pen.oval(x, y, 18, 18, color);
        }
        pen.oval(50, 13, 12, 6, _leaf, turn: -.5);
        pen.cup(const Color(0xFFEF8E7B));
      case _Food.yogurt:
        pen.oval(50, 35, 42, 20, const Color(0xFFE8DCC4));
        pen.oval(50, 26, 30, 17, const Color(0xFFF1E8D6));
        pen.oval(51, 17, 15, 12, const Color(0xFFF9F4E8));
        pen.stroke(
          Path()
            ..moveTo(36, 30)
            ..quadraticBezierTo(44, 20, 52, 27)
            ..quadraticBezierTo(58, 33, 64, 26),
          const Color(0xFFDE9A22),
          4.4,
        );
        pen.cup(const Color(0xFF6CA6CF));
      case _Food.brownie:
        pen.box(38, 55, 36, 22, const Color(0xFF6E4129), r: 4);
        pen.box(38, 47, 36, 7, const Color(0xFF8B5638), r: 3);
        pen.box(60, 40, 34, 20, const Color(0xFF6E4129), r: 4, turn: .28);
        pen.box(62, 33, 34, 7, const Color(0xFF8B5638), r: 3, turn: .28);
        for (final (x, y) in const <_At>[
          (28, 47),
          (40, 46),
          (49, 48),
          (68, 34),
        ]) {
          pen.oval(x, y, 5, 2.6, const Color(0xFFE7C58E), turn: .4);
        }
        pen.plate();
      case _Food.bun:
        pen.dome(50, 64, 30, 34, const Color(0xFFD9913D));
        pen.box(50, 63, 62, 10, const Color(0xFFB87328), r: 5);
        for (final (x, y) in const <_At>[
          (38, 46),
          (50, 40),
          (62, 46),
          (50, 51),
        ]) {
          pen.oval(x, y, 5, 3, const Color(0xFFFBE6BC), turn: .3);
        }
        pen.plate();
    }
  }

  @override
  bool shouldRepaint(_DishPainter old) => old.dish.id != dish.id;
}
