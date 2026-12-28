import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/audio/audio_manager.dart';
import '../../../shared/art/deco_art.dart';
import '../../../shared/widgets/picture_scene.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../progression/data/progression_data.dart';
import '../../progression/presentation/sticker_view.dart';
import '../../shopping/presentation/aisle_art.dart';
import '../application/game_controller.dart';
import '../domain/game_state.dart';

/// Artwork cut by tools/build_reward_art.py. Rects are in pixels of the
/// original picture (assets/source/reward.png).
const _dir = 'assets/images/reward';
const _ink = Color(0xFF43107E);

const _stars = [
  ('star_l', Rect.fromLTRB(932, 266, 1087, 418)),
  ('star_m', Rect.fromLTRB(1090, 251, 1253, 411)),
  ('star_r', Rect.fromLTRB(1257, 266, 1412, 418)),
];

/// End of a run: happy customer, coins, stars, sticker and badges.
class RewardScene extends ConsumerStatefulWidget {
  const RewardScene({super.key, required this.run});
  final MissionRun run;
  @override
  ConsumerState<RewardScene> createState() => _RewardSceneState();
}

class _RewardSceneState extends ConsumerState<RewardScene> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final audio = ref.read(audioProvider);
      audio.play(Sfx.thanks);
      Future.delayed(const Duration(milliseconds: 500), () => audio.play(Sfx.success));
      audio.say('Thank you! You are a super shop manager!');
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(gameServicesProvider);
    final (coins, stars) = ref.watch(gameControllerProvider.select((g) => (g.progress.coins, g.progress.stars)));
    final completed = ref.watch(gameControllerProvider.select((g) => g.progress.completedNumbers));
    final r = widget.run.result ?? const RunResult(coins: 0, stars: 0);
    final mission = widget.run.missionId == null ? null : s.missions.byId(widget.run.missionId!);
    final customers = {for (final o in widget.run.orders) o.customerId}.take(3).toList();
    final next = mission == null ? null : s.missions.nextMission(completed);
    final hasNext = next != null && !completed.contains(next.number);
    final c = ref.read(gameControllerProvider.notifier);
    final prizes = [
      if (r.sticker case final id?) (_Prize.sticker, id),
      for (final id in r.badges) (_Prize.badge, id),
      for (final id in r.departments) (_Prize.department, id),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF4D9BF0),
      body: LayoutBuilder(builder: (context, box) {
        final f = PictureFit(box.biggest,
            frame: const Rect.fromLTWH(25, 16, 1791, 813), above: 255, below: 120, belowShare: .4);
        final k = f.sx < f.sy ? f.sx : f.sy;
        Widget at(Rect r, Widget child) => Positioned.fromRect(rect: f.rect(r), child: child);
        Widget image(String file) => Image.asset('$_dir/$file.webp',
            fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true);
        Widget words(double l, double t, double r, double b, String text, double size, {TextStyle? style}) => at(
            Rect.fromLTRB(l, t, r, b),
            Center(
                child: FittedBox(
                    fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: style ?? pictureType(size * k, color: _ink)))));
        TextStyle white(double size, Color rim) => pictureType(size * k, color: Colors.white, shadows: [
              for (final o in const [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1), Offset(0, 1.8)])
                Shadow(color: rim, offset: o * 2 * k, blurRadius: 1.5 * k),
            ]);
        Widget count(int v, String what, double l, double r) => at(
            Rect.fromLTRB(l, 42, r, 90),
            Semantics(
              label: '$v $what',
              excludeSemantics: true,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text('$v', style: pictureType(37 * k, color: _ink))),
            ));
        Widget person(String id, double height) {
          final who = s.customers[id];
          return who.characterId == 'bella'
              ? Image.asset('assets/images/briefing/bella.webp',
                  alignment: Alignment.bottomCenter, filterQuality: FilterQuality.medium)
              : FittedBox(
                  alignment: Alignment.bottomCenter,
                  child: BrightArt(
                    child: CustomerAvatar(
                        characterId: who.characterId, variant: who.variant, pose: CustomerPose.thankful, height: height),
                  ),
                );
        }

        void home() {
          c.clearFinishedRun();
          context.go('/');
        }

        final again = mission == null;
        const homeRect = Rect.fromLTRB(778, 550, 1130, 700);

        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fromRect(rect: f.scene, child: image('scene')),

          // ---------------- TOP BAR
          words(208, 40, 562, 94, mission == null ? 'Shopping done!' : 'Level ${mission.number} Complete!', 39),
          count(coins, 'coins', 1450, 1518),
          count(stars, 'stars', 1642, 1710),

          // ---------------- LEFT: thank you!
          words(300, 192, 690, 262, 'Thank you so much!', 44),
          if (customers.firstOrNull == 'milo')
            at(const Rect.fromLTRB(300, 286, 676, 760), image('milo'))
          else if (customers.isNotEmpty)
            at(const Rect.fromLTRB(384, 304, 660, 758), person(customers.first, 400)),
          for (final (i, id) in customers.skip(1).indexed)
            at(Rect.fromLTWH(618 - i * 88, 610 + i * 22, 118, 176), person(id, 170)),

          // ---------------- RIGHT: the prizes
          if (again) ...[
            at(const Rect.fromLTRB(918, 130, 1438, 256), image('banner')),
            words(960, 146, 1392, 222, 'Shopping Done!', 56, style: white(56, const Color(0xFF4E0B78))),
          ],
          for (final (i, (file, rect)) in _stars.indexed)
            at(
              rect,
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 500 + i * 250),
                curve: Curves.elasticOut,
                builder: (_, t, child) => Transform.scale(scale: t, child: child),
                child: again || i < r.stars
                    ? image(file)
                    : Opacity(opacity: .45, child: ColorFiltered(colorFilter: greyFilter, child: image(file))),
              ),
            ),
          at(
            const Rect.fromLTRB(1032, 446, 1412, 512),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: r.coins),
                duration: const Duration(milliseconds: 1200),
                builder: (_, v, _) => Text('+$v Happy Coins', style: pictureType(43 * k, color: _ink)),
              ),
            ),
          ),
          at(
            hasNext || again ? homeRect : homeRect.shift(const Offset(222, 0)),
            PictureButton(asset: '$_dir/home.webp', label: 'Home', onTap: home),
          ),
          if (hasNext || again)
            at(
              const Rect.fromLTRB(1136, 550, 1572, 700),
              again
                  ? PictureButton(
                      asset: '$_dir/again.webp',
                      label: 'Shop again',
                      onTap: () {
                        c.clearFinishedRun();
                        context.go('/free');
                      })
                  : PictureButton(
                      asset: '$_dir/next.webp',
                      label: 'Next level',
                      onTap: () {
                        c.clearFinishedRun();
                        c.startMission(next!.missionId);
                      }),
            ),
          if (again)
            at(
              const Rect.fromLTRB(1276, 584, 1530, 654),
              IgnorePointer(
                child: ExcludeSemantics(
                  child: FittedBox(
                      fit: BoxFit.scaleDown, child: Text('Shop Again', style: white(45, const Color(0xFF075E12)))),
                ),
              ),
            ),
          if (prizes.isNotEmpty)
            at(
              const Rect.fromLTRB(736, 746, 1614, 826),
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1300),
                    curve: const Interval(.5, 1, curve: Curves.easeOutBack),
                    builder: (_, t, child) => Transform.scale(scale: t, child: child),
                    child: _PrizeStrip(prizes: prizes, size: 72 * k),
                  ),
                ),
              ),
            ),
        ]);
      }),
    );
  }
}

enum _Prize { sticker, badge, department }

/// New stickers, badges and departments, in a frame like the panel's.
class _PrizeStrip extends ConsumerWidget {
  const _PrizeStrip({required this.prizes, required this.size});
  final List<(_Prize, String)> prizes;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(gameServicesProvider);
    Widget one(Widget art, String top, String name) => Padding(
          padding: EdgeInsets.symmetric(horizontal: size * .14),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox.square(dimension: size * .84, child: art),
            SizedBox(width: size * .1),
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(top, style: pictureType(size * .25, color: const Color(0xFFC01FB0))),
              Text(name, style: pictureType(size * .34, color: _ink)),
            ]),
          ]),
        );
    return Container(
      height: size * 1.08,
      padding: EdgeInsets.symmetric(horizontal: size * .22),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E3),
        borderRadius: BorderRadius.circular(size * .54),
        border: Border.all(color: const Color(0xFF8A45EA), width: size * .06),
        boxShadow: [BoxShadow(color: const Color(0x55803060), blurRadius: size * .12, offset: Offset(0, size * .07))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (kind, id) in prizes)
          switch (kind) {
            _Prize.sticker => one(StickerView(stickerId: id, size: size * .84), 'New sticker!',
                s.customers[id.replaceFirst('thanks_', '')].name),
            _Prize.badge => switch (badgeDefs.where((d) => d.id == id).firstOrNull) {
                final d? => one(BrightArt(child: CustomPaint(painter: BadgeMedalPainter(d.color))), 'New badge!', d.name),
                null => const SizedBox.shrink(),
              },
            _Prize.department =>
              one(Image.asset('$aisleDir/tab_$id.webp', filterQuality: FilterQuality.medium), 'Now open!', s.departments[id].name),
          },
      ]),
    );
  }
}
