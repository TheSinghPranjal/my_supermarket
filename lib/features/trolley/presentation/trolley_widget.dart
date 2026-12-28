import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../shared/art/fixtures_art.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../products/domain/services/product_catalog_service.dart';
import '../../products/presentation/product_art.dart';
import '../domain/trolley.dart';

/// The hand-drawn trolley showing the real products inside it.
class ShoppingTrolleyWidget extends StatelessWidget {
  const ShoppingTrolleyWidget({
    super.key,
    required this.trolley,
    required this.catalog,
    this.width = 300,
    this.big = false,
    this.onTapProduct,
  });

  final ShoppingTrolley trolley;
  final ProductCatalogService catalog;
  final double width;
  final bool big;
  final void Function(String productId)? onTapProduct;

  @override
  Widget build(BuildContext context) {
    final w = big ? width * 1.08 : width;
    final h = w * 170 / 200;
    final units = <String>[
      for (final id in trolley.order)
        for (var i = 0; i < trolley.quantityOf(id); i++) id,
    ];
    final shown = units.take(24).toList();
    final perRow = shown.length <= 6 ? 4 : (shown.length <= 12 ? 6 : 8);
    final item = w * (perRow <= 4 ? .2 : (perRow <= 6 ? .15 : .12));
    final rows = (shown.length / perRow).ceil();
    return BounceOnChange(
      trigger: trolley.itemCount,
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: CustomPaint(painter: TrolleyBackPainter(big: big))),
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: w * .22 + (i % perRow) * (w * .66 / perRow) + ((i ~/ perRow).isOdd ? item * .3 : 0),
              top: h * .62 - item - (i ~/ perRow) * item * .55 + (rows > 2 ? item * .4 : 0) + math.sin(i * 1.7) * 3,
              width: item,
              height: item,
              child: GestureDetector(
                onTap: onTapProduct == null ? null : () => onTapProduct!(shown[i]),
                child: ProductArt(catalog[shown[i]], size: item),
              ),
            ),
          const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: TrolleyFrontPainter()))),
        ]),
      ),
    );
  }
}
