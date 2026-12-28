import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/sketch/palette.dart';
import '../../../core/sketch/sketch.dart';
import '../../../shared/art/deco_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../game/application/game_controller.dart';
import '../../game/presentation/run_screen.dart';
import '../data/progression_data.dart';

/// Sticker album, badges and a picture summary of progress.
class AlbumScreen extends ConsumerWidget {
  const AlbumScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final p = ref.watch(gameControllerProvider.select((g) => g.progress));
    final total = s.missions.missions.length;
    final done = p.completedNumbers.length;

    return SceneScaffold(
      background: const PaperPainter(tint: Palette.lilac, key: 'album'),
      title: 'My Album',
      onHome: () => context.go('/'),
      child: ListView(padding: EdgeInsets.all(24 * u), children: [
        SketchPanel(
          color: Palette.white,
          child: Row(children: [
            Text('Levels: $done / $total', style: context.ts(40)),
            SizedBox(width: 20 * u),
            Expanded(child: SketchProgress(value: total == 0 ? 0 : done / total)),
            SizedBox(width: 20 * u),
            Text('Departments: ${p.unlockedDepartments.length} / ${s.departments.departments.length}', style: context.ts(34)),
          ]),
        ),
        SizedBox(height: 16 * u),
        Text('Thank-you stickers', style: context.ts(48, color: Palette.tomato)),
        Wrap(spacing: 20 * u, runSpacing: 16 * u, children: [
          for (final c in s.customers.shoppers)
            Column(mainAxisSize: MainAxisSize.min, children: [
              StickerView(stickerId: 'thanks_${c.customerId}', size: 150 * u, earned: p.stickers.contains('thanks_${c.customerId}')),
              Text(c.name, style: context.ts(26)),
            ]),
        ]),
        SizedBox(height: 20 * u),
        Text('Badges', style: context.ts(48, color: Palette.darkGreen)),
        Wrap(spacing: 20 * u, runSpacing: 16 * u, children: [
          for (final b in badgeDefs)
            SizedBox(
              width: 230 * u,
              child: Column(children: [
                SizedBox.square(
                  dimension: 120 * u,
                  child: CustomPaint(painter: BadgeMedalPainter(b.color, earned: p.badges.contains(b.id))),
                ),
                Text(b.name, textAlign: TextAlign.center, style: context.ts(26, height: 1)),
                Text(b.description, textAlign: TextAlign.center, style: context.ts(20, color: Palette.wood, height: 1)),
              ]),
            ),
        ]),
        SizedBox(height: 20 * u),
        Text('Shop helper record', style: context.ts(48, color: Palette.deepBlue)),
        Wrap(spacing: 16 * u, runSpacing: 10 * u, children: [
          for (final e in const {
            'orders_bagged': 'Customers helped',
            'weighed': 'Things weighed',
            'scans': 'Items scanned',
            'payments': 'Payments taken',
            'restocked': 'Items put on shelves',
          }.entries)
            SketchPanel(
              color: Palette.white,
              padding: EdgeInsets.symmetric(horizontal: 18 * u, vertical: 8 * u),
              child: Text('${e.value}: ${p.stat(e.key)}', style: context.ts(30)),
            ),
        ]),
      ]),
    );
  }
}
