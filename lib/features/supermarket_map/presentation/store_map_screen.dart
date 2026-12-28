import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/checkout_art.dart';
import '../../../shared/art/fixtures_art.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../departments/domain/department.dart';
import '../../game/application/game_controller.dart';
import '../../products/presentation/product_art.dart';
import '../../shelves/domain/entities/shelf.dart';

/// Bird's-eye illustrated map of the whole supermarket.
class StoreMapScreen extends ConsumerWidget {
  const StoreMapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final g = ref.watch(gameControllerProvider);
    final look = s.progression.lookFor(g.progress);
    final depts = s.departments.departments;

    return SceneScaffold(
      background: MapPaperPainter(look),
      title: 'Store Map',
      onHome: () => context.go('/'),
      child: Padding(
        padding: EdgeInsets.fromLTRB(30 * u, 16 * u, 30 * u, 16 * u),
        child: Row(children: [
          Expanded(
            flex: 3,
            child: GridView.count(
              crossAxisCount: 3,
              childAspectRatio: 1.6,
              mainAxisSpacing: 14 * u,
              crossAxisSpacing: 14 * u,
              children: [
                for (final d in depts)
                  _DeptTile(
                    department: d,
                    open: g.progress.unlockedDepartments.contains(d.departmentId),
                    lowStock: d.shelfIds.any((id) => g.shelves[id]?.needsRestock ?? false),
                    onTap: () => showDialog(context: context, builder: (_) => _DeptDialog(department: d)),
                  ),
              ],
            ),
          ),
          SizedBox(width: 20 * u),
          Expanded(
            child: Column(children: [
              Expanded(
                child: _Place(
                  label: look.secondCheckout ? 'Checkouts (2)' : 'Checkout',
                  color: Palette.peach,
                  painter: const RegisterPainter(display: '★'),
                  onTap: () => context.push('/missions'),
                ),
              ),
              SizedBox(height: 14 * u),
              Expanded(
                child: _Place(
                  label: 'Store Room',
                  color: Palette.beige,
                  painter: const DeliveryBoxPainter(tint: Palette.orange),
                  onTap: () => context.push('/warehouse'),
                ),
              ),
              SizedBox(height: 14 * u),
              Expanded(
                child: _Place(
                  label: 'Trolleys',
                  color: Palette.sky,
                  painter: TrolleyBackPainter(big: look.bigTrolley),
                  onTap: () => context.push('/free'),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _DeptTile extends ConsumerWidget {
  const _DeptTile({required this.department, required this.open, required this.lowStock, required this.onTap});
  final Department department;
  final bool open, lowStock;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    return GestureDetector(
      onTap: onTap,
      child: SketchPanel(
        color: open ? department.tint : Palette.beige,
        seed: department.departmentId.hashCode,
        padding: EdgeInsets.all(10 * u),
        child: Row(children: [
          ProductBadge(product: s.catalog[department.iconProductId], size: 110 * u, color: Palette.cream, locked: !open),
          SizedBox(width: 10 * u),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(department.name, maxLines: 2, style: context.ts(32, height: 1)),
              if (!open) Text('Opens after level ${department.unlockAfterMission}', style: context.ts(22)),
              if (open && lowStock)
                Row(children: [
                  SketchIcon(SketchIconType.truck, size: 30 * u),
                  Text(' needs filling', style: context.ts(22, color: Palette.tomato)),
                ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({required this.label, required this.color, required this.painter, required this.onTap});
  final String label;
  final Color color;
  final CustomPainter painter;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: SketchPanel(
          color: color,
          child: Row(children: [
            AspectRatio(aspectRatio: 1.1, child: CustomPaint(painter: painter)),
            SizedBox(width: 8 * context.u),
            Expanded(child: Text(label, style: context.ts(30, height: 1))),
          ]),
        ),
      );
}

class _DeptDialog extends ConsumerWidget {
  const _DeptDialog({required this.department});
  final Department department;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final shelves = ref.watch(gameControllerProvider.select((g) => [for (final id in department.shelfIds) g.shelves[id]!]));
    return Dialog(
      backgroundColor: Colors.transparent,
      child: SketchPanel(
        color: Palette.white,
        padding: EdgeInsets.all(24 * u),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 1100 * u),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(department.name, style: context.ts(52)),
            SizedBox(height: 10 * u),
            Wrap(spacing: 14 * u, runSpacing: 10 * u, alignment: WrapAlignment.center, children: [
              for (final shelf in shelves)
                for (final slot in shelf.shelfSlots)
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    ProductArt(s.catalog[slot.productId], size: 90 * u),
                    Text(s.catalog[slot.productId].name, style: context.ts(22, height: 1)),
                    Text('${slot.quantity}/${shelf.shelfCapacity}',
                        style: context.ts(22, color: slot.stockState(shelf.shelfCapacity) == StockState.empty ? Palette.tomato : Palette.graphite)),
                  ]),
            ]),
            SizedBox(height: 16 * u),
            SketchButton(label: 'Close', icon: SketchIconType.close, size: .7, onTap: () => Navigator.of(context).pop()),
          ]),
        ),
      ),
    );
  }
}
