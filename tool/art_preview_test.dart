// Renders art preview sheets to PNG for visual review.
// Run: flutter test tool/art_preview_test.dart
// Output: build/art_preview/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/core/sketch/palette.dart';
import 'package:my_supermarket/core/sketch/sketch.dart';
import 'package:my_supermarket/features/customers/data/customers_data.dart';
import 'package:my_supermarket/features/customers/domain/entities/customer.dart';
import 'package:my_supermarket/features/customers/presentation/character_art.dart';
import 'package:my_supermarket/features/products/data/product_catalog_data.dart';
import 'package:my_supermarket/features/products/presentation/product_art.dart';
import 'package:my_supermarket/shared/art/checkout_art.dart';
import 'package:my_supermarket/shared/art/deco_art.dart';
import 'package:my_supermarket/shared/art/fixtures_art.dart';
import 'package:my_supermarket/shared/art/scene_art.dart';
import 'package:my_supermarket/shared/art/store_look.dart';

Future<void> _font() async {
  final data = File('assets/fonts/PatrickHand-Regular.ttf').readAsBytesSync();
  final loader = FontLoader('PatrickHand')..addFont(Future.value(ByteData.view(data.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester t, String name, Widget child, Size size) async {
  final key = GlobalKey();
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    home: RepaintBoundary(key: key, child: Material(child: child)),
  ));
  await t.pump();
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage();
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/art_preview').createSync(recursive: true);
    File('build/art_preview/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('art preview', (t) async {
    await _font();
    await _shot(
        t,
        'products',
        CustomPaint(
          painter: const PaperPainter(),
          child: Wrap(children: [
            for (final p in rawProductCatalog)
              SizedBox(
                width: 120,
                height: 136,
                child: Column(children: [
                  ProductArt(p, size: 110),
                  Text(p.name, style: const TextStyle(fontFamily: 'PatrickHand', fontSize: 14)),
                ]),
              ),
          ]),
        ),
        const Size(1920, 1240));
    await _shot(
        t,
        'characters',
        CustomPaint(
          painter: const PaperPainter(),
          child: Wrap(children: [
            for (final s in characterSpecs)
              for (final v in [AgeVariant.adult, AgeVariant.child])
                SketchArt(CharacterPainter(s, CustomerPose.idle, v), width: 150, height: 210),
            for (final pose in CustomerPose.values)
              SketchArt(CharacterPainter(characterSpecs[0], pose, AgeVariant.adult), width: 150, height: 210),
            SketchArt(CharacterPainter(characterSpecs[4], CustomerPose.happy, AgeVariant.elder), width: 150, height: 210),
          ]),
        ),
        const Size(1920, 1100));
    const look = StoreLook(flowers: true, balloons: true, bunting: true, windowStars: true, seasonal: true);
    await _shot(t, 'exterior', const CustomPaint(painter: ExteriorPainter(look), size: Size(1920, 1080)), const Size(1920, 1080));
    await _shot(
        t,
        'props',
        Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: AisleBackgroundPainter(Palette.sky, StoreLook(bunting: true)))),
          const Positioned(left: 20, top: 120, width: 600, height: 400, child: CustomPaint(painter: FixturePainter(FixtureKind.shelf, 3))),
          const Positioned(left: 640, top: 120, width: 400, height: 400, child: CustomPaint(painter: FixturePainter(FixtureKind.fridge, 3))),
          const Positioned(left: 1060, top: 120, width: 400, height: 300, child: CustomPaint(painter: FixturePainter(FixtureKind.crates, 2))),
          const Positioned(left: 1480, top: 120, width: 400, height: 300, child: CustomPaint(painter: FixturePainter(FixtureKind.freezer, 2))),
          const Positioned(left: 40, top: 560, width: 260, height: 220, child: CustomPaint(painter: TrolleyBackPainter())),
          const Positioned(left: 40, top: 560, width: 260, height: 220, child: CustomPaint(painter: TrolleyFrontPainter())),
          const Positioned(left: 320, top: 560, width: 400, height: 220, child: CustomPaint(painter: TruckPainter(doorOpen: .3))),
          const Positioned(left: 740, top: 560, width: 120, height: 140, child: CustomPaint(painter: ShoppingBagPainter(Palette.green, title: 'FRESH'))),
          const Positioned(left: 870, top: 560, width: 120, height: 120, child: CustomPaint(painter: DeliveryBoxPainter(tint: Palette.cheese, icon: 'DAIRY'))),
          const Positioned(left: 1000, top: 560, width: 120, height: 120, child: CustomPaint(painter: DeliveryBoxPainter(tint: Palette.cheese, open: true, icon: 'DAIRY'))),
          const Positioned(left: 1140, top: 560, width: 150, height: 150, child: CustomPaint(painter: ScannerPainter(flash: .3))),
          const Positioned(left: 1300, top: 560, width: 200, height: 175, child: CustomPaint(painter: RegisterPainter(drawerOpen: 1, display: '12'))),
          const Positioned(left: 1520, top: 560, width: 100, height: 140, child: CustomPaint(painter: CardTerminalPainter())),
          const Positioned(left: 1640, top: 560, width: 260, height: 220, child: CustomPaint(painter: ScalePainter(fill: .6, display: '450 g', target: .8))),
          for (var i = 0; i < 5; i++)
            Positioned(
                left: 40.0 + i * 130, top: 820, width: [1, 2, 5].contains([1, 2, 5, 10, 20][i]) ? 90 : 150, height: 90,
                child: CustomPaint(painter: MoneyPainter([1, 2, 5, 10, 20][i]))),
          const Positioned(left: 720, top: 820, width: 160, height: 100, child: CustomPaint(painter: HappyCardPainter())),
          const Positioned(left: 900, top: 820, width: 90, height: 90, child: CustomPaint(painter: StarIconPainter())),
          const Positioned(left: 1000, top: 820, width: 90, height: 90, child: CustomPaint(painter: CoinIconPainter())),
          const Positioned(left: 1100, top: 820, width: 90, height: 90, child: CustomPaint(painter: GiftBoxPainter(paper: Palette.pink, ribbon: Palette.sky))),
          const Positioned(left: 1200, top: 820, width: 90, height: 90, child: CustomPaint(painter: BadgeMedalPainter(Palette.green))),
          const Positioned(left: 1300, top: 820, width: 90, height: 90, child: CustomPaint(painter: HandPointerPainter())),
          const Positioned(left: 1400, top: 820, width: 90, height: 90, child: CustomPaint(painter: SpillPainter(Palette.sky))),
          const Positioned(left: 1500, top: 820, width: 90, height: 90, child: CustomPaint(painter: MopPainter())),
          const Positioned(left: 1600, top: 820, width: 90, height: 90, child: CustomPaint(painter: BinPainter())),
          const Positioned(left: 1700, top: 820, width: 90, height: 90, child: CustomPaint(painter: LockPainter())),
        ]),
        const Size(1920, 1080));
  });
}
