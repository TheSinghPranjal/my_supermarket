import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/fixtures_art.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../departments/domain/department.dart';
import '../../game/application/game_controller.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../products/presentation/product_art.dart';
import '../../warehouse/domain/warehouse.dart';

/// Delivery truck at the back door, the store room rack and boxes.
/// [onDone] is shown as the finish button (mission step or free play).
class DeliveryView extends ConsumerStatefulWidget {
  const DeliveryView({super.key, required this.onDone, this.doneLabel = 'All unpacked!'});
  final VoidCallback onDone;
  final String doneLabel;
  @override
  ConsumerState<DeliveryView> createState() => _DeliveryViewState();
}

class _DeliveryViewState extends ConsumerState<DeliveryView> with TickerProviderStateMixin {
  late final AnimationController _arrive =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();
  late final AnimationController _door = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  final _opened = <String, Map<String, int>>{};

  SupermarketGameController get c => ref.read(gameControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(audioProvider).play(Sfx.truck));
    if (ref.read(gameControllerProvider).warehouse.truck == TruckState.doorOpen) _door.value = 1;
  }

  @override
  void dispose() {
    _arrive.dispose();
    _door.dispose();
    super.dispose();
  }

  Department _deptFor(ProductCategory cat) => ref.read(gameServicesProvider).departments.forCategory(cat);

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final wh = ref.watch(gameControllerProvider.select((g) => g.warehouse));
    final s = ref.watch(gameServicesProvider);
    final inTruck = wh.boxes.where((b) => b.state == BoxState.inTruck).toList();
    final stored = wh.boxes.where((b) => b.state == BoxState.stored).toList();
    final allOpen = s.warehouse.allOpened(wh);

    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final boxSize = h * .17;
      return Stack(children: [
        // Truck drives in from the left.
        AnimatedBuilder(
          animation: _arrive,
          builder: (_, child) {
            final t = Curves.easeOutCubic.transform(_arrive.value);
            return Positioned(left: -w * .5 + t * (w * .52), top: h * .12, width: w * .46, height: h * .55, child: child!);
          },
          child: GestureDetector(
            onTap: () {
              if (wh.truck != TruckState.doorOpen) {
                c.openTruckDoor();
                ref.read(audioProvider).play(Sfx.door);
                _door.forward();
              }
            },
            child: AnimatedBuilder(
              animation: Listenable.merge([_door, _arrive]),
              builder: (_, _) => CustomPaint(painter: TruckPainter(doorOpen: _door.value, wheelTurn: _arrive.value * 6)),
            ),
          ),
        ),
        // Boxes in the truck (once open)
        if (wh.truck == TruckState.doorOpen)
          Positioned(
            left: w * .03,
            top: h * .66,
            width: w * .4,
            height: h * .24,
            child: Wrap(spacing: 6 * u, runSpacing: 6 * u, children: [
              for (final b in inTruck)
                Draggable<String>(
                  data: b.boxId,
                  feedback: _BoxArt(box: b, size: boxSize * 1.1, icon: _deptFor(b.category).iconProductId, tint: _deptFor(b.category).tint),
                  childWhenDragging: SizedBox.square(dimension: boxSize),
                  child: GestureDetector(
                    onTap: () => _unload(b),
                    child: _BoxArt(box: b, size: boxSize, icon: _deptFor(b.category).iconProductId, tint: _deptFor(b.category).tint),
                  ),
                ),
            ]),
          ),
        if (wh.truck != TruckState.doorOpen && inTruck.isNotEmpty)
          Positioned(
            left: w * .1,
            top: h * .7,
            child: Row(children: [
              TutorialHand(size: 80 * u),
              Text('Tap the truck to open the door!', style: context.ts(36)),
            ]),
          ),
        // Store room rack (drop target)
        Positioned(
          right: w * .02,
          top: h * .03,
          width: w * .55,
          height: h * .72,
          child: DragTarget<String>(
            onAcceptWithDetails: (d) {
              final b = wh.boxes.where((x) => x.boxId == d.data).firstOrNull;
              if (b != null) _unload(b);
            },
            builder: (_, cand, _) => Stack(children: [
              Positioned.fill(child: CustomPaint(painter: const StorageRackPainter(3))),
              if (cand.isNotEmpty) Positioned.fill(child: Container(color: Palette.sun.withValues(alpha: .18))),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(24 * u, 12 * u, 24 * u, 12 * u),
                  child: Wrap(spacing: 14 * u, runSpacing: 18 * u, children: [
                    for (final b in stored)
                      GestureDetector(onTap: () => _open(b), child: _BoxArt(box: b, size: boxSize, icon: _deptFor(b.category).iconProductId, tint: _deptFor(b.category).tint)),
                    for (final e in _opened.entries)
                      _OpenedBox(contents: e.value, size: boxSize, catalog: (id) => s.catalog[id]),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        Positioned(
          left: w * .45,
          bottom: h * .04,
          child: SketchPanel(
            color: Palette.white,
            padding: EdgeInsets.symmetric(horizontal: 20 * u, vertical: 6 * u),
            child: Text(
              inTruck.isNotEmpty
                  ? 'Move ${inTruck.length} box${inTruck.length == 1 ? '' : 'es'} to the store room'
                  : stored.isNotEmpty
                      ? 'Tap each box to open it'
                      : 'Everything is unpacked!',
              style: context.ts(34),
            ),
          ),
        ),
        Positioned(
          right: w * .02,
          bottom: h * .02,
          child: SketchButton(
            label: widget.doneLabel,
            icon: SketchIconType.check,
            color: Palette.green,
            enabled: allOpen,
            onTap: widget.onDone,
          ),
        ),
      ]);
    });
  }

  void _unload(DeliveryBox b) {
    if (c.unloadBox(b.boxId)) {
      ref.read(audioProvider).play(Sfx.place);
      ref.read(audioProvider).bump();
    }
  }

  void _open(DeliveryBox b) {
    final got = c.openBox(b.boxId);
    if (got.isNotEmpty) {
      ref.read(audioProvider).play(Sfx.boxOpen);
      setState(() => _opened[b.boxId] = got);
    }
  }
}

class _BoxArt extends StatelessWidget {
  const _BoxArt({required this.box, required this.size, required this.icon, required this.tint});
  final DeliveryBox box;
  final double size;
  final String icon;
  final Color tint;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * 1.2,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: CustomPaint(painter: DeliveryBoxPainter(tint: tint))),
          Positioned(
            top: size * .3,
            child: Consumer(builder: (_, ref, _) => ProductArt(ref.read(gameServicesProvider).catalog[icon], size: size * .45)),
          ),
        ]),
      );
}

class _OpenedBox extends StatelessWidget {
  const _OpenedBox({required this.contents, required this.size, required this.catalog});
  final Map<String, int> contents;
  final double size;
  final ProductDefinition Function(String) catalog;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: .6, end: 1),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutBack,
        builder: (_, t, child) => Transform.scale(scale: t, child: child),
        child: SizedBox(
          width: size * 1.2,
          height: size,
          child: Stack(alignment: Alignment.bottomCenter, children: [
            Positioned.fill(child: CustomPaint(painter: DeliveryBoxPainter(tint: Palette.beige, open: true))),
            Positioned(
              top: 0,
              child: Row(children: [for (final id in contents.keys.take(3)) ProductArt(catalog(id), size: size * .38)]),
            ),
            Text('+${contents.values.fold(0, (a, b) => a + b)}', style: context.ts(26)),
          ]),
        ),
      );
}

class DeliveryScene extends ConsumerWidget {
  const DeliveryScene({super.key, required this.onHome, this.title});
  final VoidCallback onHome;
  final String? title;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final s = ref.watch(gameServicesProvider);
    return SceneScaffold(
      background: WarehouseScenePainter(s.progression.lookFor(progress)),
      title: title ?? 'Delivery Day',
      onHome: onHome,
      child: DeliveryView(onDone: () => ref.read(gameControllerProvider.notifier).finishDelivery()),
    );
  }
}
