import 'package:flutter/material.dart';

import '../../../shared/art/deco_art.dart';
import '../../../shared/art/store_look.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../products/presentation/product_art.dart';

/// Artwork cut by tools/build_shop_art.py (the shop), build_aisle_art.py and
/// build_goods_art.py (the goods). All rects in the aisle are in pixels of
/// the original picture (assets/source/bakery.png).
const aisleDir = 'assets/images/aisle';
const aisleFrame = Rect.fromLTWH(16, 17, 1768, 836);

/// Everything shown on every aisle page, decoded up front.
const aisleCommonArt = [
  'scene', 'sign', 'shelf2', 'shelf3', 'prev', 'next', 'crate', 'crate_front', 'tray', 'bear', 'trolley_front', 'tab_on', 'checkout', 'home', 'help', 'check',
];

/// Goods drawn in the pictures: width, height, and how far they hang below
/// the front edge of their crate (negative: they stand behind it).
const producePictures = <String, (double, double, double)>{
  'apple': (144.5, 81, 2),
  'banana': (118, 84, 3),
  'orange': (118.5, 80, 2),
  'mango': (128.5, 81.5, 2),
  'grapes': (124.5, 85.5, 5),
  'watermelon': (144, 85, 2),
  'strawberry': (142.5, 96.5, 15),
  'carrot': (138, 91.5, 4),
  'tomato': (120.5, 79.5, 1),
  'potato': (124, 71, 2),
  'onion': (125, 76.5, 1),
  'cabbage': (123, 83, 1),
  'capsicum': (131, 86, 1),
  'cucumber': (132, 75, 6),
  'pumpkin': (125, 86, 2),
  'bread': (159, 105, -4),
  'buns': (168, 88, -4),
  'croissant': (164, 93, -4),
  'muffin': (155, 96, -4),
  'cookies': (162, 91, -4),
  'donut': (172, 92, -4),
  'cupcake': (158, 113, -4),
  'cake': (151, 102, -4),
  'milk': (154, 128, -4),
  'cheese': (149, 99, -4),
  'butter': (146, 99, -4),
  'yogurt': (168, 96, -4),
  'cream': (174, 118, -4),
  'paneer': (214, 105, -4),
  'lassi': (168, 120, -4),
};

/// Bakery and dairy goods stand in a wide tray instead of a crate.
const trayGoods = {
  'bread', 'buns', 'croissant', 'muffin', 'cookies', 'donut', 'cupcake', 'cake', //
  'milk', 'cheese', 'butter', 'yogurt', 'cream', 'paneer', 'lassi',
};

/// Goods that also have a picture of a single one, for the list and trolley.
const _singles = {
  'apple', 'banana', 'carrot', 'croissant', 'muffin', 'donut', 'cake', //
  'milk', 'cheese', 'yogurt', 'cream', 'paneer', 'lassi',
};

/// The picture of one [id], as it lies in the list and the trolley.
String goodsFile(String id) => _singles.contains(id) ? 'one_$id' : 'p_$id';

/// A product as it looks in the aisle: cut from the picture where the
/// picture has it, otherwise the sketch art in the picture's brighter colours.
class AisleProduct extends StatelessWidget {
  const AisleProduct(this.product, {super.key, required this.size});
  final ProductDefinition product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final id = product.productId;
    if (!producePictures.containsKey(id)) return BrightArt(child: ProductArt(product, size: size));
    return Image.asset('$aisleDir/${goodsFile(id)}.webp',
        width: size, height: size, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
  }
}

/// Lifts the pastel sketch art to the saturated colours of the picture.
class BrightArt extends StatelessWidget {
  const BrightArt({super.key, required this.child});
  final Widget child;

  static const _s = 1.65, _r = .213 * (1 - _s), _g = .715 * (1 - _s), _b = .072 * (1 - _s);
  static const _filter = ColorFilter.matrix([
    _r + _s, _g, _b, 0, 2, //
    _r, _g + _s, _b, 0, 2, //
    _r, _g, _b + _s, 0, 2, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) => ColorFiltered(colorFilter: _filter, child: child);
}

/// Turns a button grey until it can be used.
const greyFilter = ColorFilter.matrix([
  .28, .5, .12, 0, 38, //
  .28, .5, .12, 0, 34, //
  .28, .5, .12, 0, 28, //
  0, 0, 0, 1, 0,
]);

/// Decorations bought in My Store, in the free corners of the picture.
/// Paints in picture pixels relative to [aisleFrame].
class AisleDecoPainter extends CustomPainter {
  const AisleDecoPainter(this.look);
  final StoreLook look;

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / aisleFrame.width, s.height / aisleFrame.height);
    c.translate(-aisleFrame.left, -aisleFrame.top);
    if (look.bunting) {
      Deco.bunting(c, const Offset(1312, 26), const Offset(1500, 26), 20);
      Deco.bunting(c, const Offset(270, 26), const Offset(486, 26), 20);
    }
    if (look.balloons) Deco.balloonBunch(c, const Offset(70, 440), 140);
    if (look.flowers) Deco.flowerPot(c, const Offset(1752, 560), 70);
    if (look.seasonal) Deco.seasonal(c, const Offset(1366, 500), 62);
    c.restore();
  }

  @override
  bool shouldRepaint(AisleDecoPainter old) => old.look.key != look.key;
}

/// Glass doors of the fridge and freezer; [open] slides them aside.
class GlassDoorPainter extends CustomPainter {
  const GlassDoorPainter(this.open, {required this.freezer});
  final double open;
  final bool freezer;

  @override
  void paint(Canvas c, Size s) {
    if (open == 1 && !freezer) return; // slid right out of the way
    c.save();
    c.clipRect(Offset.zero & s);
    // Cool light inside, even when open.
    c.drawRect(Rect.fromLTWH(0, 0, s.width, s.height * 431 / 445), Paint()..color = (freezer ? const Color(0xFF7FC8FF) : const Color(0xFFAEE4FF)).withValues(alpha: .16));
    final w = s.width / 2, k = s.height / 445;
    for (final left in [true, false]) {
      final x = left ? -open * w * .97 : w + open * w * .97;
      final door = Rect.fromLTWH(x, 0, w, s.height * 431 / 445).deflate(3 * k);
      final shape = RRect.fromRectAndRadius(door, Radius.circular(12 * k));
      c.drawRRect(
          shape,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFFE4F7FF).withValues(alpha: freezer ? .82 : .66),
                const Color(0xFF8FD3F8).withValues(alpha: freezer ? .68 : .5),
              ],
            ).createShader(door));
      c.save();
      c.clipRRect(shape);
      final shine = Paint()..color = Colors.white.withValues(alpha: .34);
      for (final (at, width) in [(.18, 46.0), (.34, 18.0)]) {
        final sx = door.left + door.width * at;
        c.drawPath(
            Path()
              ..moveTo(sx + 120 * k, door.top)
              ..lineTo(sx + (120 + width) * k, door.top)
              ..lineTo(sx + width * k - 40 * k, door.bottom)
              ..lineTo(sx - 40 * k, door.bottom)
              ..close(),
            shine);
      }
      c.restore();
      c.drawRRect(shape, Paint()..style = PaintingStyle.stroke..strokeWidth = 9 * k..color = const Color(0xFF2F6DB5));
      c.drawRRect(shape, Paint()..style = PaintingStyle.stroke..strokeWidth = 5 * k..color = const Color(0xFFB9D9F7));
      final hx = left ? door.right - 24 * k : door.left + 24 * k;
      final handle = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(hx, s.height * .5), width: 12 * k, height: 92 * k), Radius.circular(6 * k));
      c.drawRRect(handle, Paint()..color = const Color(0xFFE8262B));
      c.drawRRect(handle, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5 * k..color = const Color(0xFF7A0F12));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(GlassDoorPainter old) => old.open != open || old.freezer != freezer;
}
