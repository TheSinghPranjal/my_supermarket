import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../game/application/game_controller.dart';
import '../../shelves/presentation/restock_scene.dart';
import 'delivery_scene.dart';

/// Free play store room: order a truck, unpack boxes, refill any shelf.
class WarehouseScreen extends ConsumerStatefulWidget {
  const WarehouseScreen({super.key});
  @override
  ConsumerState<WarehouseScreen> createState() => _WarehouseScreenState();
}

class _WarehouseScreenState extends ConsumerState<WarehouseScreen> {
  String? _department;
  bool _deliveryOpen = false;

  @override
  Widget build(BuildContext context) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final g = ref.watch(gameControllerProvider);
    final c = ref.read(gameControllerProvider.notifier);
    final pending = g.warehouse.hasPendingDelivery;
    final open = s.departments.departments.where((d) => g.progress.unlockedDepartments.contains(d.departmentId)).toList();

    Widget body;
    if (_deliveryOpen || pending) {
      body = DeliveryView(
        key: ValueKey(g.warehouse.deliveryCounter),
        doneLabel: 'Tidy up',
        onDone: () {
          c.tidyWarehouse();
          setState(() => _deliveryOpen = false);
        },
      );
    } else if (_department != null) {
      body = RestockView(departmentId: _department!, onDone: () => setState(() => _department = null));
    } else {
      body = Column(children: [
        SizedBox(height: 12 * u),
        SketchPanel(
          color: Palette.white,
          padding: EdgeInsets.symmetric(horizontal: 24 * u, vertical: 6 * u),
          child: Text('${g.warehouse.backroomUnits} items in the store room', style: context.ts(38)),
        ),
        SizedBox(height: 12 * u),
        SketchButton(
          label: 'Call the delivery truck',
          icon: SketchIconType.truck,
          color: Palette.orange,
          sound: Sfx.truck,
          onTap: () {
            c.orderDelivery();
            setState(() => _deliveryOpen = true);
          },
        ),
        SizedBox(height: 16 * u),
        Text('Or pick a department to refill:', style: context.ts(34, color: Palette.white)),
        Expanded(
          child: Center(
            child: Wrap(spacing: 18 * u, runSpacing: 14 * u, alignment: WrapAlignment.center, children: [
              for (final d in open)
                GestureDetector(
                  onTap: () => setState(() => _department = d.departmentId),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ProductBadge(product: s.catalog[d.iconProductId], size: 140 * u, color: d.tint),
                    Text(d.name, style: context.ts(28, color: Palette.white)),
                  ]),
                ),
            ]),
          ),
        ),
      ]);
    }

    return SceneScaffold(
      background: WarehouseScenePainter(s.progression.lookFor(g.progress)),
      title: 'Store Room',
      onHome: () => context.go('/'),
      onBack: () {
        if (_department != null) {
          setState(() => _department = null);
        } else if (context.canPop()) {
          context.pop();
        } else {
          context.go('/free');
        }
      },
      child: body,
    );
  }
}
