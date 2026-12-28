import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../game/application/game_controller.dart';
import '../../products/presentation/product_art.dart';
import '../domain/entities/shelf.dart';
import '../domain/services/shelf_inventory_service.dart';
import 'department_view.dart';

/// Store-room stock on the left, a department's shelves on the right.
/// Drag a product onto its matching slot (or tap a slot) to restock.
class RestockView extends ConsumerStatefulWidget {
  const RestockView({super.key, required this.departmentId, this.targetShelfId, this.onDone, this.doneEnabled = true});
  final String departmentId;
  final String? targetShelfId;
  final VoidCallback? onDone;
  final bool doneEnabled;
  @override
  ConsumerState<RestockView> createState() => _RestockViewState();
}

class _RestockViewState extends ConsumerState<RestockView> {
  final _wiggles = <String, int>{};
  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  void _restock(Shelf shelf, int i, String productId) {
    final audio = ref.read(audioProvider);
    if (widget.targetShelfId != null && shelf.shelfId != widget.targetShelfId) {
      GentleHint.show(context, 'Fill the shelf with the sparkle first!', ref: ref);
      return;
    }
    final slot = shelf.shelfSlots[i];
    final o = c.restockSlot(shelf.shelfId, i, productId);
    switch (o) {
      case ShelfOutcome.ok:
        audio.play(Sfx.place);
        audio.bump();
      case ShelfOutcome.wrongSlot:
      case ShelfOutcome.wrongShelf:
        audio.play(Sfx.oops);
        setState(() => _wiggles[slot.slotId] = (_wiggles[slot.slotId] ?? 0) + 1);
        GentleHint.show(context, 'That spot is for ${c.product(slot.productId).nameFor(2).toLowerCase()}!', ref: ref);
      case ShelfOutcome.slotFull:
        GentleHint.show(context, 'That spot is full already!', ref: ref);
      case ShelfOutcome.noBackroomStock:
        c.quickRestockSlot(shelf.shelfId, i);
        audio.play(Sfx.truck);
        GentleHint.show(context, 'The truck brought more!', color: Palette.sky, ref: ref);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final g = ref.watch(gameControllerProvider);
    final dept = s.departments[widget.departmentId];
    final look = s.progression.lookFor(g.progress);
    final productIds = <String>{
      for (final id in dept.shelfIds)
        for (final slot in g.shelves[id]!.shelfSlots) slot.productId,
    }.toList();
    final target = widget.targetShelfId == null ? null : g.shelves[widget.targetShelfId];
    final highlight = target == null ? const <String>{} : {for (final sl in target.shelfSlots) if (sl.quantity < target.shelfCapacity) sl.productId};

    return Row(children: [
      SizedBox(
        width: context.screen.width * .24,
        child: Padding(
          padding: EdgeInsets.all(10 * u),
          child: SketchPanel(
            color: Palette.beige,
            child: Column(children: [
              Text('Store room', style: context.ts(36)),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 6 * u,
                  crossAxisSpacing: 6 * u,
                  children: [
                    for (final id in productIds)
                      Builder(builder: (context) {
                        final have = g.warehouse.stock[id] ?? 0;
                        final art = Column(mainAxisSize: MainAxisSize.min, children: [
                          ProductArt(s.catalog[id], size: 84 * u),
                          Text('× $have', style: context.ts(26)),
                        ]);
                        return Draggable<String>(
                          data: id,
                          feedback: ProductArt(s.catalog[id], size: 100 * u),
                          onDragStarted: () => ref.read(audioProvider).play(Sfx.pickup),
                          child: Opacity(opacity: have > 0 ? 1 : .45, child: art),
                        );
                      }),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
      Expanded(
        child: Column(children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(10 * u),
              child: DepartmentView(
                department: dept,
                look: look,
                draggable: false,
                highlight: highlight,
                wiggles: _wiggles,
                onPick: (shelfId, i, _) {
                  final shelf = ref.read(gameControllerProvider).shelves[shelfId]!;
                  _restock(shelf, i, shelf.shelfSlots[i].productId);
                },
                slotBuilder: (shelf, i, child) => DragTarget<String>(
                  onAcceptWithDetails: (d) => _restock(shelf, i, d.data),
                  builder: (_, cand, _) => Container(
                    decoration: cand.isEmpty
                        ? null
                        : BoxDecoration(color: Palette.sun.withValues(alpha: .3), borderRadius: BorderRadius.circular(16 * u)),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: 10 * u),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(
                target == null ? 'Drag from the store room, or tap a spot to fill it' : 'Fill every spot on the glowing shelf!',
                style: context.ts(32, color: Palette.white),
              ),
              SizedBox(width: 20 * u),
              if (widget.onDone != null)
                SketchButton(label: 'Done', icon: SketchIconType.check, color: Palette.green, enabled: widget.doneEnabled, onTap: widget.onDone!),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

class RestockScene extends ConsumerWidget {
  const RestockScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.read(gameControllerProvider.notifier);
    final g = ref.watch(gameControllerProvider);
    final s = ref.watch(gameServicesProvider);
    final shelfId = c.restockShelfId;
    final shelf = g.shelves[shelfId];
    if (shelf == null) return const SizedBox.shrink();
    final dept = s.departments[shelf.departmentId];
    return SceneScaffold(
      background: AisleBackgroundPainter(dept.tint, s.progression.lookFor(g.progress)),
      title: title ?? 'Fill the Shelves',
      onHome: onHome,
      actions: [RoundSketchButton(SketchIconType.help, size: .8, semantic: 'Help me', onTap: c.restockHelp)],
      child: RestockView(
        departmentId: dept.departmentId,
        targetShelfId: shelf.shelfId,
        doneEnabled: !shelf.needsRestock,
        onDone: () {
          if (!c.finishRestock()) GentleHint.show(context, 'A few spots still need filling!', ref: ref);
        },
      ),
    );
  }
}
