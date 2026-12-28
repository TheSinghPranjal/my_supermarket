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
const shelfInside = Rect.fromLTRB(528, 227, 1314, 672);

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
  late final _door = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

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
    final rows = shelves.length > 2 ? const [(228.0, 366.0), (392.0, 511.0), (537.0, 657.0)] : const [(228.0, 437.0), (464.0, 657.0)];
    return LayoutBuilder(builder: (context, box) {
      final kx = box.maxWidth / shelfInside.width, ky = box.maxHeight / shelfInside.height;
      return Stack(children: [
        Positioned.fill(
          child: Image.asset('$aisleDir/shelf${rows.length}.webp',
              fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
        ),
        for (var r = 0; r < shelves.length; r++)
          for (var i = 0; i < shelves[r].shelfSlots.length; i++)
            _slot(shelves[r], i, rows[r], kx, ky),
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
                    top: 8 * ky,
                    child: GestureDetector(
                      onTap: _toggleDoor,
                      child: _Pill(scale: ky * .6, child: Text('Close', style: pictureType(24 * ky))),
                    ),
                  ),
          ),
        ],
      ]);
    });
  }

  Widget _slot(Shelf shelf, int i, (double, double) row, double kx, double ky) {
    const five = [619.0, 777.0, 932.0, 1086.0, 1235.0];
    final n = shelf.shelfSlots.length;
    final cell = n == 5 ? 150.0 : 760 / n;
    final centre = n == 5 ? five[i] : 541 + cell * (i + .5);
    final (top, bottom) = row;
    final slot = shelf.shelfSlots[i];
    return Positioned(
      left: (centre - cell / 2 - shelfInside.left) * kx,
      width: cell * kx,
      top: (top - shelfInside.top) * ky,
      // The number hangs a little over the edge of the shelf.
      height: (bottom - top + 11) * ky,
      child: _Slot(
        shelf: shelf,
        index: i,
        kx: kx,
        ky: ky,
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
      const under = 11.0; // room below the crate for the number
      const lip = under + 31; // front edge of the crate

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

      Widget crate(String file) => Positioned(
            left: (w - 148 * kx) / 2,
            width: 148 * kx,
            height: 68 * ky,
            bottom: (under - 2) * ky,
            child: Image.asset('$aisleDir/$file.webp',
                fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
          );

      Widget content = Wiggle(
        trigger: wiggle,
        child: Stack(clipBehavior: Clip.none, children: [
          crate('crate'),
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
                    constraints: BoxConstraints(minWidth: 26 * ky),
                    child: Text(stocked ? '${slot.quantity}' : 'Empty',
                        textAlign: TextAlign.center, style: pictureType((stocked ? 27 : 20) * ky)),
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
