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
    final text = (h * (wide ? .52 : .38)).clamp(0.0, 27 * scale);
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
        Expanded(flex: 8, child: fit(count)),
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
          width: (wide ? 46 * scale : 30 * scale),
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

/// Glossy green progress bar at the foot of the card.
class ListProgressBar extends StatelessWidget {
  const ListProgressBar({super.key, required this.value});
  final double value;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
        builder: (_, v, _) => CustomPaint(painter: _BarPainter(v), size: Size.infinite),
      );
}

class _BarPainter extends CustomPainter {
  const _BarPainter(this.value);
  final double value;

  @override
  void paint(Canvas c, Size s) {
    final k = s.height / 28;
    final all = RRect.fromRectAndRadius((Offset.zero & s).deflate(1.5 * k), Radius.circular(s.height / 2));
    c.drawRRect(all, Paint()..color = value > 0 ? const Color(0xFF1D8F1A) : const Color(0xFFE3D3B4));
    c.save();
    c.clipRRect(all);
    final fill = Rect.fromLTWH(0, 0, s.width * value, s.height);
    c.drawRect(
        fill,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF7BE02A), Color(0xFF3FC014), Color(0xFF1F9A12)],
          ).createShader(Offset.zero & s));
    if (value > 0) {
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(12 * k, 5 * k, (fill.width - 24 * k).clamp(0, s.width), 4 * k), Radius.circular(2 * k)),
          Paint()..color = Colors.white.withValues(alpha: .45));
    }
    c.restore();
    c.drawRRect(
        all,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * k
          ..color = value > 0 ? const Color(0xFF0C5A14) : const Color(0xFFA9793F));
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.value != value;
}
