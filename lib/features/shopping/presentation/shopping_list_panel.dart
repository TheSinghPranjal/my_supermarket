import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/widgets/picture_scene.dart';
import '../../products/domain/services/product_catalog_service.dart';
import '../domain/entities/shopping_list.dart';
import 'aisle_art.dart';

/// The rows on the picture's list card: art + name + progress + green tick.
/// Long lists use two columns so everything stays on the card.
class ShoppingListRows extends StatelessWidget {
  const ShoppingListRows({super.key, required this.list, required this.catalog, required this.junior, required this.scale});
  final ShoppingList list;
  final ProductCatalogService catalog;
  final bool junior;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final items = list.requestedItems;
    final columns = items.length > 3 ? 2 : 1;
    final rows = (items.length / columns).ceil();
    return LayoutBuilder(builder: (context, box) {
      final h = (box.maxHeight / rows).clamp(0.0, 71 * scale);
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) SizedBox(width: double.infinity, height: 0, child: CustomPaint(painter: Stitches(scale))),
          SizedBox(
            height: h,
            child: Row(children: [
              for (var c = 0; c < columns; c++)
                Expanded(
                  child: r * columns + c < items.length
                      ? _row(items[r * columns + c], h, columns == 1)
                      : const SizedBox.shrink(),
                ),
            ]),
          ),
        ],
      ]);
    });
  }

  Widget _row(ShoppingListItem item, double h, bool wide) {
    final p = catalog[item.productId];
    final count = '${item.collectedQuantity} / ${item.requiredQuantity}';
    final text = (h * (wide ? .52 : .38)).clamp(0.0, 31 * scale);
    Widget fit(String t) => FittedBox(
        fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(t, maxLines: 1, style: pictureType(text)));
    final Widget middle;
    if (junior) {
      middle = FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(children: [
          for (var i = 0; i < item.requiredQuantity; i++)
            Container(
              margin: EdgeInsets.only(right: 5 * scale),
              width: h * .36,
              height: h * .36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < item.collectedQuantity ? const Color(0xFF35B81A) : Colors.white,
                border: Border.all(color: pictureInk, width: 2 * scale),
              ),
            ),
        ]),
      );
    } else if (wide) {
      middle = Row(children: [
        Expanded(flex: 11, child: fit(p.nameFor(item.requiredQuantity))),
        SizedBox(width: 6 * scale),
        Expanded(flex: 7, child: Align(alignment: Alignment.centerRight, child: fit(count))),
        SizedBox(width: 8 * scale),
      ]);
    } else {
      middle = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Flexible(child: fit(p.nameFor(item.requiredQuantity))), Flexible(child: fit(count))],
      );
    }
    return Semantics(
      label: 'Found ${item.collectedQuantity} of ${item.requiredQuantity} ${p.nameFor(item.requiredQuantity)}',
      excludeSemantics: true,
      child: Row(children: [
        AisleProduct(p, size: h * .88),
        SizedBox(width: (wide ? 12 : 4) * scale),
        Expanded(child: middle),
        SizedBox(
          width: (wide ? 40 * scale : 30 * scale),
          child: AnimatedScale(
            scale: item.completed ? 1 : 0,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            child: Image.asset('$aisleDir/check.webp', height: h * .56, filterQuality: FilterQuality.medium),
          ),
        ),
      ]),
    );
  }
}

/// The stitched line between two rows, here and on the receipt.
class Stitches extends CustomPainter {
  const Stitches(this.scale);
  final double scale;

  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0xFFC79A7C)
      ..strokeWidth = 1.8 * scale;
    for (var x = 0.0; x < s.width; x += 13 * scale) {
      c.drawLine(Offset(x, 0), Offset(math.min(x + 8 * scale, s.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(Stitches old) => old.scale != scale;
}
