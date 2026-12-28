import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/shopper.dart';
import '../../game/application/game_controller.dart';
import '../../shopping/presentation/aisle_art.dart';
import '../domain/mission.dart';

/// Artwork cut by tools/build_briefing_art.py. Rects are in pixels of the
/// original picture (assets/source/briefing.png), which lines up with the
/// game map behind it.
const _dir = 'assets/images/briefing';
const _ink = Color(0xFF2E0F63);
const _pink = Color(0xFFD414DC);

/// Customer presents the mission and the picture shopping list.
class MissionBriefing extends ConsumerStatefulWidget {
  const MissionBriefing({super.key, required this.mission});
  final SupermarketMission mission;

  static Future<void> show(BuildContext context, SupermarketMission mission) => showGeneralDialog(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Close',
        barrierColor: const Color(0x59200A3C),
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => MissionBriefing(mission: mission),
        transitionBuilder: (_, a, _, child) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
              scale: Tween(begin: .86, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
        ),
      );

  @override
  ConsumerState<MissionBriefing> createState() => _MissionBriefingState();
}

class _MissionBriefingState extends ConsumerState<MissionBriefing> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(audioProvider).say(widget.mission.story));
  }

  void _go() {
    final c = ref.read(gameControllerProvider.notifier);
    if (c.run != null) c.abandonRun();
    if (c.startMission(widget.mission.missionId)) {
      Navigator.of(context).pop();
      context.push('/play');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mission = widget.mission;
    final s = ref.watch(gameServicesProvider);
    final junior = ref.watch(gameControllerProvider.select((g) => g.progress.isJunior));
    final order = mission.orders.isEmpty ? null : mission.orders.first;
    final items = order == null ? <String, int>{} : (junior ? s.lists.trimForJunior(order.items) : order.items);
    final queue = mission.orders.skip(1).toList();
    // The crate makes way when a longer list or several jobs need the room.
    final crate = items.isEmpty ? mission.requiredActivities.length == 1 : items.length <= 2;
    final right = crate ? 1064.0 : 1392.0;
    // The first levels are only shopping, so there are no steps to explain.
    final steps = items.isNotEmpty && (mission.requiredActivities.length > 1 || queue.isNotEmpty);

    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(builder: (context, box) {
        // Same placement as the game map behind the popup.
        final f = PictureFit(box.biggest,
            frame: const Rect.fromLTWH(15, 15, 1778, 838), above: 255, below: 120, belowShare: .32);
        final k = f.sx < f.sy ? f.sx : f.sy;
        Widget at(double l, double t, double r, double b, Widget child) =>
            Positioned.fromRect(rect: f.rect(Rect.fromLTRB(l, t, r, b)), child: child);
        Widget image(String file) => Image.asset('$_dir/$file.webp',
            fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
        Widget fit(Widget child) => Center(child: FittedBox(fit: BoxFit.scaleDown, child: child));
        void close() => Navigator.of(context).pop();

        return Stack(children: [
          at(316, 160, 1486, 812, image('panel')),
          at(
            642, 196, 1172, 274,
            fit(Text('Level ${mission.number}: ${mission.title}',
                maxLines: 1,
                style: pictureType(50 * k, color: Colors.white, shadows: [
                  for (final o in const [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1), Offset(0, 1.8)])
                    Shadow(color: const Color(0xFF8E0A3A), offset: o * 2 * k, blurRadius: 1.5 * k),
                ]))),
          ),
          at(724, 328, 1302, 424, fit(_Story(mission.story, [for (final d in s.departments.departments) d.name], k))),

          // ---------------- who is asking
          if (mission.customerId == 'milo')
            at(386, 335, 706, 658, image('milo'))
          else if (mission.customerId == 'bella')
            at(392, 330, 600, 642, Image.asset('$_dir/bella.webp', filterQuality: FilterQuality.medium))
          else
            Positioned.fromRect(
              // Clear of the yellow rays beside the speech bubble.
              rect: f.rect(switch (mission.customerId) {
                'ollie' => const Rect.fromLTRB(384, 334, 664, 622),
                'coco' => const Rect.fromLTRB(373, 311, 653, 651),
                'poppy' => const Rect.fromLTRB(360, 330, 620, 630),
                _ => const Rect.fromLTRB(400, 334, 664, 622),
              }),
              child: Shopper(characterId: mission.customerId, pose: CustomerPose.shopping),
            ),

          // ---------------- what they need
          if (crate) at(1072, 434, 1405, 620, image('crate')),
          at(
            crate ? 716 : 694, crate ? 452 : 437, right, crate ? (steps ? 578 : 598) : (items.length > 5 ? 556 : 543),
            Center(
              child: items.isEmpty
                  ? _Tray(scale: k, child: fit(_Steps(mission.requiredActivities, const [], 54 * k)))
                  : _Tray(scale: k, child: _Items(items: items, junior: junior, large: !crate, scale: k)),
            ),
          ),
          if (steps)
            at(crate ? 716 : 694, crate ? 584 : 560, right, crate ? 624 : 606,
                fit(_Steps(mission.requiredActivities, queue, (crate ? 34 : 37) * k))),

          // ---------------- buttons
          at(550, 628, 882, 747, PictureButton(asset: '$_dir/not_now.webp', label: 'Not now', onTap: close)),
          at(905, 628, 1268, 747, PictureButton(asset: '$_dir/go.webp', label: "Let's go!", sound: Sfx.greet, onTap: _go)),
          at(1372, 179, 1464, 271, PictureButton(asset: '$_dir/close.webp', label: 'Close', onTap: close)),
        ]);
      }),
    );
  }
}

/// The story, with department names picked out in pink.
class _Story extends StatelessWidget {
  const _Story(this.text, this.names, this.scale);
  final String text;
  final List<String> names;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    // Two short sentences read best on a line each.
    final parts = text.split(RegExp(r'(?<=[.!?]) '));
    final lines = parts.length == 2 && parts.every((p) => p.length <= 38) ? parts.join('\n') : text;
    lines.splitMapJoin(
      RegExp(names.map(RegExp.escape).join('|')),
      onMatch: (m) {
        spans.add(TextSpan(text: m[0], style: const TextStyle(color: _pink)));
        return '';
      },
      onNonMatch: (t) {
        spans.add(TextSpan(text: t));
        return '';
      },
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 574 * scale),
      child: Text.rich(TextSpan(children: spans),
          textAlign: TextAlign.center, style: pictureType(36 * scale, color: _ink).copyWith(height: 1.3)),
    );
  }
}

/// Soft inset tray behind the items.
class _Tray extends StatelessWidget {
  const _Tray({required this.child, required this.scale});
  final Widget child;
  final double scale;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minWidth: 310 * scale),
        padding: EdgeInsets.symmetric(horizontal: 26 * scale, vertical: 3 * scale),
        decoration: BoxDecoration(
          color: const Color(0xFFF8E9E1),
          borderRadius: BorderRadius.circular(52 * scale),
          border: Border.all(color: const Color(0xFFFFF7EE), width: 2.5 * scale),
          boxShadow: [BoxShadow(color: const Color(0x40B98A80), blurRadius: 5 * scale, offset: Offset(0, 4 * scale))],
        ),
        child: child,
      );
}

class _Items extends StatelessWidget {
  const _Items({required this.items, required this.junior, required this.large, required this.scale});

  /// The tray has the whole width, without the crate beside it.
  final bool large;
  final Map<String, int> items;
  final bool junior;
  final double scale;

  @override
  Widget build(BuildContext context) => Consumer(builder: (context, ref, _) {
        final catalog = ref.watch(gameServicesProvider).catalog;
        final all = items.entries.toList();
        final rows = all.length > 5 ? 2 : 1;
        final perRow = (all.length / rows).ceil();
        final size = (rows == 2 ? 58 : (all.length == 1 ? 118 : (large ? 98 : 88))) * scale;
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var r = 0; r < rows; r++)
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final e in all.skip(r * perRow).take(perRow))
                  Semantics(
                    label: '${e.value} ${catalog[e.key].nameFor(e.value)}',
                    excludeSemantics: true,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: size * .1),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        AisleProduct(catalog[e.key], size: size),
                        // Little ones match pictures; the list counts for them.
                        if (!junior) ...[
                          SizedBox(width: size * (all.length == 1 ? .24 : .06)),
                          Text('× ${e.value}', style: pictureType(size * (large ? .45 : .42), color: _ink, weight: 700)),
                        ],
                      ]),
                    ),
                  ),
              ]),
          ]),
        );
      });
}

/// What happens in this level, then who is waiting in the queue.
class _Steps extends StatelessWidget {
  const _Steps(this.activities, this.queue, this.size);
  final List<MissionActivity> activities;
  final List<CustomerOrder> queue;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final a in activities)
          Container(
            margin: EdgeInsets.symmetric(horizontal: size * .12),
            padding: EdgeInsets.symmetric(horizontal: size * .3, vertical: size * .06),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFCF4),
              borderRadius: BorderRadius.circular(size),
              border: Border.all(color: const Color(0xFFB9692B), width: size * .055),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              BrightArt(child: SketchIcon(activityIcon(a), size: size * .82)),
              SizedBox(width: size * .14),
              Text(a.label, style: pictureType(size * .62, color: _ink)),
            ]),
          ),
        if (queue.isNotEmpty) ...[
          SizedBox(width: size * .2),
          Text('then', style: pictureType(size * .62, color: _ink)),
          for (final o in queue)
            SizedBox(width: size * 1.1, height: size * 1.25, child: Shopper(characterId: o.customerId)),
        ],
      ]);
}

SketchIconType activityIcon(MissionActivity a) => switch (a) {
      MissionActivity.shop => SketchIconType.trolley,
      MissionActivity.weigh => SketchIconType.scale,
      MissionActivity.scan => SketchIconType.scan,
      MissionActivity.pay => SketchIconType.coin,
      MissionActivity.bag => SketchIconType.bag,
      MissionActivity.giftWrap => SketchIconType.gift,
      MissionActivity.delivery => SketchIconType.truck,
      MissionActivity.restock => SketchIconType.store,
      MissionActivity.sort => SketchIconType.check,
      MissionActivity.clean => SketchIconType.broom,
      MissionActivity.claw => SketchIconType.hand,
      MissionActivity.popcorn => SketchIconType.sparkle,
      MissionActivity.decorate => SketchIconType.star,
      MissionActivity.samples => SketchIconType.slice,
      MissionActivity.flowers => SketchIconType.flower,
    };
