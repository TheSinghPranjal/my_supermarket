import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../departments/domain/department.dart';
import '../../game/application/game_controller.dart';
import '../../shelves/domain/entities/shelf.dart';
import '../../shelves/presentation/department_view.dart' show SlotRef;
import 'aisle_art.dart';

/// Inside of the shelf unit in the picture.
const shelfInside = Rect.fromLTRB(505, 248, 1303, 652);

/// The shelf unit leans, so its inside is a little wider at the foot.
class ShelfClipper extends CustomClipper<Path> {
  const ShelfClipper();
  static const _edge = [(533.0, 248.0), (1276.0, 248.0), (1286.0, 555.0), (1299.0, 575.0), (1299.0, 652.0), (510.0, 652.0), (510.0, 575.0), (523.0, 555.0)];

  @override
  Path getClip(Size size) => Path()
    ..addPolygon([
      for (final (x, y) in _edge)
        Offset((x - shelfInside.left) / shelfInside.width * size.width, (y - shelfInside.top) / shelfInside.height * size.height),
    ], true);

  @override
  bool shouldReclip(ShelfClipper old) => false;
}

/// Room below a crate for its number.
const _under = 16.0;

/// One department on the picture's wooden shelves, every crate tappable.
class PictureShelf extends ConsumerStatefulWidget {
  const PictureShelf({
    super.key,
    required this.department,
    required this.onPick,
    this.highlight = const {},
    this.handOn,
    this.wiggles = const {},
  });

  final Department department;

  /// Tap on a slot; [from] is the global position of the tap.
  final void Function(String shelfId, int slotIndex, Offset from) onPick;

  /// Product ids to softly glow (Junior help).
  final Set<String> highlight;

  /// Product id to show the tutorial hand on.
  final String? handOn;

  /// slotId → wiggle counter (wrong-product feedback).
  final Map<String, int> wiggles;

  @override
  ConsumerState<PictureShelf> createState() => _PictureShelfState();
}

class _PictureShelfState extends ConsumerState<PictureShelf> with SingleTickerProviderStateMixin {
  late final _door = AnimationController(vsync: this, duration: const Duration(milliseconds: 380),
      value: _freezer ? 0 : 1); // the fridge stands open, like in the picture

  bool get _freezer => widget.department.fixture == DepartmentFixture.freezer;
  bool get _hasDoor => _freezer || widget.department.fixture == DepartmentFixture.fridge;

  @override
  void dispose() {
    _door.dispose();
    super.dispose();
  }

  void _toggleDoor() {
    ref.read(audioProvider).play(Sfx.door);
    _door.isCompleted || _door.velocity > 0 ? _door.reverse() : _door.forward();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.department;
    final shelves = ref.watch(gameControllerProvider.select((s) => [for (final id in d.shelfIds) s.shelves[id]!]));
    // Where crates stand, in picture pixels: row tops and bottoms.
    final rows = shelves.length > 2 ? const [(256.0, 369.0), (399.0, 497.0), (527.0, 625.0)] : const [(262.0, 441.0), (476.0, 626.0)];
    return LayoutBuilder(builder: (context, box) {
      final kx = box.maxWidth / shelfInside.width, ky = box.maxHeight / shelfInside.height;
      return Stack(children: [
        Positioned.fill(
          child: Image.asset('$aisleDir/shelf${rows.length}.webp',
              fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
        ),
        for (var r = 0; r < shelves.length; r++)
          for (var i = 0; i < shelves[r].shelfSlots.length; i++)
            _slot(shelves[r], i, r, rows, kx, ky),
        if (_hasDoor) ...[
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _door,
                builder: (_, _) => CustomPaint(painter: GlassDoorPainter(_door.value, freezer: _freezer)),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _door,
            builder: (_, _) => _door.value < .5
                ? Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleDoor,
                      child: Center(
                        child: _Pill(
                          scale: ky,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            SketchIcon(SketchIconType.hand, size: 44 * ky),
                            SizedBox(width: 8 * ky),
                            Text(_freezer ? 'Tap to open the freezer' : 'Tap to open the fridge', style: pictureType(28 * ky)),
                          ]),
                        ),
                      ),
                    ),
                  )
                : Positioned(
                    right: 34 * kx,
                    top: 10 * ky,
                    child: GestureDetector(
                      onTap: _toggleDoor,
                      child: _Pill(
                        scale: ky * .72,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('Close', style: pictureType(27 * ky)),
                          SizedBox(width: 6 * ky),
                          Text('×', style: pictureType(34 * ky, color: const Color(0xFF9A4E12)).copyWith(height: .8)),
                        ]),
                      ),
                    ),
                  ),
          ),
        ],
      ]);
    });
  }

  Widget _slot(Shelf shelf, int i, int r, List<(double, double)> rows, double kx, double ky) {
    // Four to a shelf stand exactly where the picture has them.
    const four = [[621.0, 814.0, 1005.0, 1195.0], [611.0, 811.0, 1012.0, 1207.0]];
    final n = shelf.shelfSlots.length;
    final cell = 750 / n;
    final centre = n == 4 && r < 2 ? four[r][i] : 529.5 + cell * (i + .5);
    final (top, bottom) = rows[r];
    final zoom = rows.length > 2 ? .9 : 1.0;
    final slot = shelf.shelfSlots[i];
    return Positioned(
      left: (centre - cell / 2 - shelfInside.left) * kx,
      width: cell * kx,
      top: (top - shelfInside.top) * ky,
      // The number hangs a little over the edge of the shelf.
      height: (bottom - top + _under * zoom) * ky,
      child: _Slot(
        shelf: shelf,
        index: i,
        kx: kx * zoom,
        ky: ky * zoom,
        highlight: widget.highlight.contains(slot.productId),
        showHand: widget.handOn == slot.productId,
        wiggle: widget.wiggles[slot.slotId] ?? 0,
        onTap: (from) => widget.onPick(shelf.shelfId, i, from),
      ),
    );
  }
}

class _Slot extends ConsumerWidget {
  const _Slot({
    required this.shelf,
    required this.index,
    required this.kx,
    required this.ky,
    required this.highlight,
    required this.showHand,
    required this.wiggle,
    required this.onTap,
  });

  final Shelf shelf;
  final int index, wiggle;
  final double kx, ky;
  final bool highlight, showHand;
  final void Function(Offset from) onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slot = shelf.shelfSlots[index];
    final product = ref.watch(gameServicesProvider).catalog[slot.productId];
    final state = slot.stockState(shelf.shelfCapacity);
    final stocked = slot.quantity > 0;
    final cut = producePictures[slot.productId];

    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      const lip = _under + 31; // front edge of the crate

      Widget goods;
      if (cut != null) {
        final (pw, ph, hang) = cut;
        goods = Positioned(
          left: (w - pw * kx) / 2,
          width: pw * kx,
          height: ph * ky,
          bottom: (lip - hang) * ky,
          child: Image.asset('$aisleDir/p_${slot.productId}.webp',
              fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
        );
      } else {
        final size = ((h / ky - lip) * .98).clamp(60.0, 124.0) * (kx < ky ? kx : ky);
        goods = Positioned(
          left: 0,
          right: 0,
          height: size,
          bottom: (lip - 11) * ky,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            if (slot.quantity != 1)
              Transform.translate(offset: Offset(size * .2, -size * .05), child: AisleProduct(product, size: size)),
            Transform.translate(
                offset: Offset(slot.quantity == 1 ? 0 : -size * .16, 0), child: AisleProduct(product, size: size)),
          ]),
        );
      }
      if (!stocked) {
        goods = Positioned.fill(child: Opacity(opacity: .3, child: Stack(clipBehavior: Clip.none, children: [goods])));
      }

      final tray = trayGoods.contains(slot.productId);
      final wide = tray ? math.max(188.0, (cut?.$1 ?? 0) + 30) : 148.0;
      Widget crate(String file) => Positioned(
            left: (w - wide * kx) / 2,
            width: wide * kx,
            height: (tray ? 65 : 68) * ky,
            bottom: (_under - 2) * ky,
            child: Image.asset('$aisleDir/$file.webp',
                fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
          );

      Widget content = Wiggle(
        trigger: wiggle,
        child: Stack(clipBehavior: Clip.none, children: [
          crate(tray ? 'tray' : 'crate'),
          goods,
          if (cut == null) crate('crate_front'),
        ]),
      );
      if (stocked) {
        content = Draggable<SlotRef>(
          data: SlotRef(shelf.shelfId, index, slot.productId),
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: FractionalTranslation(
              translation: const Offset(-.5, -.5), child: AisleProduct(product, size: 110 * ky)),
          childWhenDragging: Opacity(opacity: .6, child: content),
          onDragStarted: () => ref.read(audioProvider).play(Sfx.pickup),
          child: content,
        );
      }

      return Semantics(
        button: true,
        label: '${product.name}, ${slot.quantity} left',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => onTap(d.globalPosition),
          child: Stack(clipBehavior: Clip.none, children: [
            if (highlight && stocked)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                        radius: .62, colors: [const Color(0xFFFFF27A).withValues(alpha: .95), const Color(0x00FFE24A)]),
                  ),
                ),
              ),
            Positioned.fill(child: content),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 38 * ky,
              child: Center(
                child: _Pill(
                  scale: ky * .72,
                  color: switch (state) {
                    StockState.empty => const Color(0xFFFF9C8A),
                    StockState.low => const Color(0xFFFFDF5E),
                    _ => null,
                  },
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: 34 * ky),
                    child: Text(stocked ? '${slot.quantity}' : 'Empty',
                        textAlign: TextAlign.center, style: pictureType((stocked ? 30 : 20) * ky)),
                  ),
                ),
              ),
            ),
            if (showHand && stocked)
              Positioned(right: -6 * kx, bottom: -14 * ky, child: IgnorePointer(child: TutorialHand(size: 84 * ky))),
          ]),
        ),
      );
    });
  }
}

/// Cream label with a brown rim, like the stock numbers in the picture.
class _Pill extends StatelessWidget {
  const _Pill({required this.child, required this.scale, this.color});
  final Widget child;
  final double scale;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: 26 * scale, vertical: 5 * scale),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40 * scale),
          border: Border.all(color: const Color(0xFF7E3712), width: 3.4 * scale),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: color == null
                ? const [Color(0xFFFFFBEE), Color(0xFFF6E3C4)]
                : [Color.lerp(color, Colors.white, .35)!, color!],
          ),
        ),
        child: child,
      );
}
