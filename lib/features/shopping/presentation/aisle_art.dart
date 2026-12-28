import 'package:flutter/material.dart';

import '../../../shared/art/deco_art.dart';
import '../../../shared/art/store_look.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../products/presentation/product_art.dart';

/// Artwork cut by tools/build_aisle_art.py. All rects in the aisle are in
/// pixels of the original picture (assets/source/aisle.png).
const aisleDir = 'assets/images/aisle';
const aisleFrame = Rect.fromLTWH(14, 14, 1780, 837);

/// Everything shown on every aisle page, decoded up front.
const aisleCommonArt = [
  'scene', 'sign', 'shelf2', 'shelf3', 'crate', 'crate_front', 'bear', 'trolley_front', 'tab_on', 'checkout', 'home', 'help', 'check',
];

/// Produce drawn in the picture: width, height, and how far it hangs below
/// the front edge of its crate.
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
};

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
    final file = id == 'apple' || id == 'banana' ? 'one_$id' : 'p_$id';
    return Image.asset('$aisleDir/$file.webp',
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
      Deco.bunting(c, const Offset(1140, 24), const Offset(1300, 24), 20);
      Deco.bunting(c, const Offset(545, 24), const Offset(692, 24), 20);
    }
    if (look.balloons) Deco.balloonBunch(c, const Offset(92, 425), 165);
    if (look.flowers) Deco.flowerPot(c, const Offset(1772, 690), 92);
    if (look.seasonal) Deco.seasonal(c, const Offset(1505, 812), 88);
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
