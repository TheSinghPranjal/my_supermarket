import 'package:flutter/painting.dart';

import '../../core/sketch/palette.dart';

/// Everything about the store's appearance that upgrades and decorations
/// change. Painters take this so purchases are visible.
class StoreLook {
  const StoreLook({
    this.floorStyle = 0,
    this.shelfPaint = Palette.wood,
    this.flowers = false,
    this.balloons = false,
    this.bunting = false,
    this.windowStars = false,
    this.seasonal = false,
    this.welcomeMat = false,
    this.secondFloor = false,
    this.secondCheckout = false,
    this.biggerWarehouse = false,
    this.biggerShelves = false,
    this.bigTrolley = false,
    this.biggerFridge = false,
  });

  final int floorStyle;
  final Color shelfPaint;
  final bool flowers, balloons, bunting, windowStars, seasonal, welcomeMat;
  final bool secondFloor, secondCheckout, biggerWarehouse, biggerShelves, bigTrolley, biggerFridge;

  String get key => [
        floorStyle,
        shelfPaint.toARGB32(),
        flowers, balloons, bunting, windowStars, seasonal, welcomeMat,
        secondFloor, secondCheckout, biggerWarehouse, biggerShelves, bigTrolley, biggerFridge,
      ].map((e) => e is bool ? (e ? 1 : 0) : e).join('.');
}
