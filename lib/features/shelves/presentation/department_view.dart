import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/fixtures_art.dart';
import '../../../shared/art/store_look.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../departments/domain/department.dart';
import '../../game/application/game_controller.dart';
import '../../products/presentation/product_art.dart';
import '../domain/entities/shelf.dart';

/// Payload carried while dragging a product off a shelf.
class SlotRef {
  const SlotRef(this.shelfId, this.slotIndex, this.productId);
  final String shelfId;
  final int slotIndex;
  final String productId;
}

FixtureKind fixtureKindOf(DepartmentFixture f) => switch (f) {
      DepartmentFixture.shelf => FixtureKind.shelf,
      DepartmentFixture.crates => FixtureKind.crates,
      DepartmentFixture.fridge => FixtureKind.fridge,
      DepartmentFixture.freezer => FixtureKind.freezer,
    };

/// One department's fixture with every slot interactive.
class DepartmentView extends ConsumerStatefulWidget {
  const DepartmentView({
    super.key,
    required this.department,
    required this.look,
    required this.onPick,
    this.highlight = const {},
    this.handOn,
    this.wiggles = const {},
    this.draggable = true,
    this.slotBuilder,
  });

  final Department department;
  final StoreLook look;

  /// Tap on a stocked slot; [from] is the global centre of the product.
  final void Function(String shelfId, int slotIndex, Offset from) onPick;

  /// Product ids to softly glow (Junior help).
  final Set<String> highlight;

  /// Product id to show the tutorial hand on.
  final String? handOn;

  /// slotId → wiggle counter (wrong-product feedback).
  final Map<String, int> wiggles;
  final bool draggable;

  /// Optional override used by the restock scene to wrap slots in DragTargets.
  final Widget Function(Shelf shelf, int slotIndex, Widget child)? slotBuilder;

  @override
  ConsumerState<DepartmentView> createState() => _DepartmentViewState();
}

class _DepartmentViewState extends ConsumerState<DepartmentView> with SingleTickerProviderStateMixin {
  late final AnimationController _door;

  @override
  void initState() {
    super.initState();
    _door = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  }

  bool get _hasDoor =>
      widget.department.fixture == DepartmentFixture.fridge || widget.department.fixture == DepartmentFixture.freezer;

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
    final u = context.u;
    final d = widget.department;
    final shelves = ref.watch(gameControllerProvider.select((s) => [for (final id in d.shelfIds) s.shelves[id]!]));
    final kind = fixtureKindOf(d.fixture);
    final freezer = d.fixture == DepartmentFixture.freezer;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final top = freezer ? h * .2 : (kind == FixtureKind.crates ? h * .07 : h * .02);
      final rowH = (h - top - h * .02) / shelves.length;
      return Stack(children: [
        Positioned.fill(
          child: CustomPaint(
            painter: FixturePainter(kind, shelves.length,
                wood: widget.look.shelfPaint,
                capacityUp: widget.look.biggerShelves || (_hasDoor && widget.look.biggerFridge)),
          ),
        ),
        for (var r = 0; r < shelves.length; r++)
          for (var i = 0; i < shelves[r].shelfSlots.length; i++)
            Positioned(
              left: w * .03 + (w * .94) * i / shelves[r].shelfSlots.length,
              width: w * .94 / shelves[r].shelfSlots.length,
              top: top + rowH * r,
              height: rowH - 16 * u,
              child: _wrap(shelves[r], i, _SlotView(
                shelf: shelves[r],
                index: i,
                highlight: widget.highlight.contains(shelves[r].shelfSlots[i].productId),
                showHand: widget.handOn == shelves[r].shelfSlots[i].productId,
                wiggle: widget.wiggles[shelves[r].shelfSlots[i].slotId] ?? 0,
                draggable: widget.draggable,
                onTap: (from) => widget.onPick(shelves[r].shelfId, i, from),
              )),
            ),
        if (_hasDoor) ...[
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _door,
                builder: (_, _) => CustomPaint(painter: FridgeDoorPainter(_door.value, freezer: freezer)),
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
                        child: SketchPanel(
                          color: Palette.white,
                          padding: EdgeInsets.symmetric(horizontal: 26 * u, vertical: 10 * u),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            SketchIcon(SketchIconType.hand, size: 50 * u),
                            SizedBox(width: 8 * u),
                            Text(freezer ? 'Tap to open the freezer' : 'Tap to open the fridge', style: context.ts(36)),
                          ]),
                        ),
                      ),
                    ),
                  )
                : Positioned(
                    right: 10 * u,
                    top: freezer ? h * .02 : 10 * u,
                    child: SketchButton(label: 'Close', icon: SketchIconType.close, size: .6, onTap: _toggleDoor),
                  ),
          ),
        ],
      ]);
    });
  }

  Widget _wrap(Shelf shelf, int i, Widget child) =>
      widget.slotBuilder == null ? child : widget.slotBuilder!(shelf, i, child);
}

class _SlotView extends ConsumerWidget {
  const _SlotView({
    required this.shelf,
    required this.index,
    required this.highlight,
    required this.showHand,
    required this.wiggle,
    required this.draggable,
    required this.onTap,
  });

  final Shelf shelf;
  final int index;
  final bool highlight, showHand, draggable;
  final int wiggle;
  final void Function(Offset from) onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final slot = shelf.shelfSlots[index];
    final product = ref.watch(gameServicesProvider).catalog[slot.productId];
    final state = slot.stockState(shelf.shelfCapacity);
    return LayoutBuilder(builder: (context, box) {
      final size = (box.maxHeight * .78).clamp(30.0, box.maxWidth * .78);
      final copies = slot.quantity.clamp(0, 3);
      final art = SizedBox(
        width: size * 1.3,
        height: size,
        child: Stack(clipBehavior: Clip.none, children: [
          for (var k = copies - 1; k >= 0; k--)
            Positioned(left: k * size * .15, top: k * -size * .04, child: ProductArt(product, size: size)),
        ]),
      );
      Widget content;
      if (slot.quantity <= 0) {
        content = Opacity(
          opacity: .35,
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(Palette.beige, BlendMode.modulate),
            child: ProductArt(product, size: size * .8),
          ),
        );
      } else {
        content = Wiggle(trigger: wiggle, child: art);
        if (draggable) {
          content = Draggable<SlotRef>(
            data: SlotRef(shelf.shelfId, index, slot.productId),
            feedback: Transform.scale(scale: 1.15, child: ProductArt(product, size: size)),
            childWhenDragging: Opacity(opacity: .5, child: art),
            onDragStarted: () => ref.read(audioProvider).play(Sfx.pickup),
            child: content,
          );
        }
      }
      return Semantics(
        button: true,
        label: '${product.name}, ${slot.quantity} left',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => onTap(d.globalPosition),
          child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
            if (highlight && slot.quantity > 0)
              Positioned(
                bottom: 0,
                child: Container(
                  width: size * 1.2,
                  height: size * 1.05,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Palette.sun.withValues(alpha: .9), Palette.sun.withValues(alpha: 0)]),
                  ),
                ),
              ),
            content,
            // stock badge
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 8 * u, vertical: 1 * u),
                decoration: BoxDecoration(
                  color: switch (state) {
                    StockState.empty => Palette.tomato,
                    StockState.low => Palette.cheese,
                    _ => Palette.white.withValues(alpha: .85),
                  },
                  borderRadius: BorderRadius.circular(20 * u),
                  border: Border.all(color: Palette.graphite, width: 1.5),
                ),
                child: Text(slot.quantity == 0 ? 'Empty' : '${slot.quantity}', style: context.ts(24, height: 1.1)),
              ),
            ),
            if (showHand && slot.quantity > 0)
              Positioned(right: -size * .2, bottom: -size * .35, child: TutorialHand(size: size * .9)),
          ]),
        ),
      );
    });
  }
}
