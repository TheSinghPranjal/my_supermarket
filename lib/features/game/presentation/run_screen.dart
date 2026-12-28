import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../core/sketch/sketch.dart';
import '../../../shared/art/deco_art.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../bagging/presentation/bagging_scene.dart';
import '../../checkout/presentation/checkout_scene.dart';
import '../../customers/domain/entities/customer.dart';
import '../../customers/presentation/customer_avatar.dart';
import '../../delivery/presentation/delivery_scene.dart';
import '../../minigames/presentation/minigames.dart';
import '../../missions/domain/mission.dart';
import '../../payment/presentation/payment_scene.dart';
import '../../progression/data/progression_data.dart';
import '../../shelves/presentation/restock_scene.dart';
import '../../shopping/presentation/aisle_scene.dart';
import '../../weighing/presentation/weighing_scene.dart';
import '../application/game_controller.dart';
import '../domain/game_state.dart';

/// Hosts the active mission / free-play run and shows the scene for the
/// current step. The run lives in the controller, so leaving and coming
/// back (or restarting the app) resumes exactly here.
class RunScreen extends ConsumerWidget {
  const RunScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(gameControllerProvider.select((g) => g.run));
    final services = ref.watch(gameServicesProvider);
    void home() => context.go('/');

    if (run == null) {
      return SceneScaffold(
        background: const PaperPainter(tint: Palette.cream, key: 'norun'),
        onHome: home,
        child: Center(child: Text('Nothing to do right now. Pick a level!', style: context.ts(44))),
      );
    }
    if (run.finished) return RewardScene(run: run);

    final mission = run.missionId == null ? null : services.missions.byId(run.missionId!);
    final orders = run.orders.length;
    final title = mission == null
        ? 'Free Shopping'
        : '${mission.number}. ${mission.title}${orders > 1 ? '  (customer ${run.orderIndex + 1}/$orders)' : ''}';
    final step = run.step!;
    final key = ValueKey('${run.runId}_${run.stepIndex}');

    final Widget scene = switch (step.activity) {
      MissionActivity.shop => AisleScene(key: key, onHome: home, title: title),
      MissionActivity.weigh => WeighingScene(key: key, onHome: home, title: title),
      MissionActivity.scan => CheckoutScene(key: key, onHome: home, title: title),
      MissionActivity.pay => PaymentScene(key: key, onHome: home, title: title),
      MissionActivity.bag => BaggingScene(key: key, onHome: home, title: title),
      MissionActivity.delivery => DeliveryScene(key: key, onHome: home, title: title),
      MissionActivity.restock => RestockScene(key: key, onHome: home, title: title),
      _ => TaskScene(key: key, onHome: home, title: title, mission: mission),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(.04, 0), end: Offset.zero).animate(a), child: child),
      ),
      child: scene,
    );
  }
}

/// Mini-game steps inside a mission.
class TaskScene extends ConsumerWidget {
  const TaskScene({super.key, required this.onHome, required this.title, required this.mission});
  final VoidCallback onHome;
  final String title;
  final SupermarketMission? mission;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = context.u;
    final run = ref.watch(gameControllerProvider.select((g) => g.run));
    final progress = ref.watch(gameControllerProvider.select((g) => g.progress));
    final services = ref.watch(gameServicesProvider);
    final c = ref.read(gameControllerProvider.notifier);
    if (run == null || run.step == null) return const SizedBox.shrink();
    final task = run.task;
    final a = run.step!.activity;
    final look = services.progression.lookFor(progress);

    final Widget game = switch (a) {
      MissionActivity.sort => SortGame(
          products: mission?.taskProducts ?? const [],
          done: task.done,
          onSort: (p, d) => c.sortItem(p, d) != SortOutcome.wrong,
        ),
      MissionActivity.clean => CleanGame(count: task.target, done: task.done, onClean: c.taskProgress),
      MissionActivity.claw => ClawGame(count: task.target, done: task.done, onWin: c.taskProgress),
      MissionActivity.popcorn => PopcornGame(count: task.target, done: task.done, onFill: c.taskProgress),
      MissionActivity.giftWrap => GiftWrapGame(count: task.target, done: task.done, onWrap: c.taskProgress),
      MissionActivity.samples => SamplesGame(
          products: mission?.taskProducts ?? const ['bread'],
          count: task.target,
          done: task.done,
          onServe: c.taskProgress,
        ),
      MissionActivity.flowers => FlowerStallGame(count: task.target, done: task.done, onSell: c.taskProgress),
      MissionActivity.decorate => DecorateGame(
          chosen: task.done.firstOrNull,
          onChoose: (id) {
            ref.read(audioProvider).play(Sfx.sparkle);
            c.chooseDecoration(id);
          },
        ),
      _ => const SizedBox.shrink(),
    };

    return SceneScaffold(
      background: AisleBackgroundPainter(_tintFor(a), look),
      title: title,
      onHome: onHome,
      child: Stack(children: [
        Positioned.fill(child: game),
        Positioned(
          right: 24 * u,
          bottom: 20 * u,
          child: Row(children: [
            if (task.target > 1)
              SizedBox(width: 260 * u, child: SketchProgress(value: task.target == 0 ? 0 : task.progress / task.target)),
            SizedBox(width: 16 * u),
            SketchButton(
              label: 'Done',
              icon: SketchIconType.check,
              color: Palette.green,
              enabled: task.complete,
              sound: Sfx.success,
              onTap: () => c.finishTask(),
            ),
          ]),
        ),
      ]),
    );
  }

  static Color _tintFor(MissionActivity a) => switch (a) {
        MissionActivity.sort => Palette.sky,
        MissionActivity.clean => Palette.mint,
        MissionActivity.claw => Palette.purple,
        MissionActivity.popcorn => Palette.tomato,
        MissionActivity.giftWrap => Palette.pink,
        MissionActivity.samples => Palette.cheese,
        MissionActivity.flowers => Palette.mint,
        _ => Palette.cheese,
      };
}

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
    final u = context.u;
    final s = ref.watch(gameServicesProvider);
    final completed = ref.watch(gameControllerProvider.select((g) => g.progress.completedNumbers));
    final r = widget.run.result ?? const RunResult(coins: 0, stars: 0);
    final mission = widget.run.missionId == null ? null : s.missions.byId(widget.run.missionId!);
    final customers = {for (final o in widget.run.orders) o.customerId}.toList();
    final next = mission == null ? null : s.missions.nextMission(completed);
    final c = ref.read(gameControllerProvider.notifier);

    return SceneScaffold(
      background: const PaperPainter(tint: Palette.sun, key: 'reward'),
      title: mission == null ? 'Shopping done!' : 'Level ${mission.number} complete!',
      child: Row(children: [
        Expanded(
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final id in customers.take(3))
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (id == customers.first) SpeechBubble(child: Text('Thank you so much!', style: context.ts(34))),
                CustomerAvatar(characterId: s.customers[id].characterId, variant: s.customers[id].variant,
                    pose: CustomerPose.thankful, height: 360 * u),
              ]),
          ]),
        ),
        SizedBox(
          width: context.screen.width * .45,
          child: Center(
            child: SketchPanel(
              padding: EdgeInsets.all(26 * u),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < 3; i++)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: 500 + i * 250),
                      curve: Curves.elasticOut,
                      builder: (_, t, child) => Transform.scale(scale: t, child: child),
                      child: SizedBox.square(
                        dimension: 110 * u,
                        child: CustomPaint(painter: StarIconPainter(filled: mission == null || i < r.stars)),
                      ),
                    ),
                ]),
                SizedBox(height: 10 * u),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox.square(dimension: 60 * u, child: const CustomPaint(painter: CoinIconPainter())),
                  SizedBox(width: 8 * u),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: TweenAnimationBuilder<int>(
                        tween: IntTween(begin: 0, end: r.coins),
                        duration: const Duration(milliseconds: 1200),
                        builder: (_, v, _) => Text('+$v Happy Coins', style: context.ts(50)),
                      ),
                    ),
                  ),
                ]),
                if (r.sticker != null) ...[
                  SizedBox(height: 10 * u),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(child: Text('New sticker! ', style: context.ts(36, color: Palette.tomato))),
                    StickerView(stickerId: r.sticker!, size: 120 * u),
                  ]),
                ],
                for (final b in r.badges)
                  Builder(builder: (context) {
                    final def = badgeDefs.where((d) => d.id == b).firstOrNull;
                    if (def == null) return const SizedBox.shrink();
                    return Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox.square(dimension: 70 * u, child: CustomPaint(painter: BadgeMedalPainter(def.color))),
                      Flexible(child: Text(' Badge: ${def.name}', maxLines: 2, style: context.ts(32))),
                    ]);
                  }),
                for (final d in r.departments)
                  Text('New department open: ${s.departments[d].name}!', textAlign: TextAlign.center, style: context.ts(34, color: Palette.darkGreen)),
                SizedBox(height: 20 * u),
                Wrap(spacing: 14 * u, runSpacing: 10 * u, alignment: WrapAlignment.center, children: [
                  SketchButton(
                    label: 'Home',
                    icon: SketchIconType.home,
                    size: .85,
                    onTap: () {
                      c.clearFinishedRun();
                      context.go('/');
                    },
                  ),
                  if (next != null && !completed.contains(next.number))
                    SketchButton(
                      label: 'Next level',
                      icon: SketchIconType.play,
                      color: Palette.green,
                      onTap: () {
                        c.clearFinishedRun();
                        c.startMission(next.missionId);
                      },
                    ),
                  if (mission == null)
                    SketchButton(
                      label: 'Shop again',
                      icon: SketchIconType.trolley,
                      color: Palette.sky,
                      onTap: () {
                        c.clearFinishedRun();
                        context.go('/free');
                      },
                    ),
                ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A sticker: the customer's portrait in a round die-cut frame.
class StickerView extends ConsumerWidget {
  const StickerView({super.key, required this.stickerId, this.size = 140, this.earned = true});
  final String stickerId;
  final double size;
  final bool earned;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customerId = stickerId.replaceFirst('thanks_', '');
    final s = ref.watch(gameServicesProvider);
    final customer = s.customers.exists(customerId) ? s.customers[customerId] : null;
    return SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: earned ? Palette.white : Palette.beige,
            border: Border.all(color: earned ? Palette.cheese : Palette.grey, width: size * .05),
            boxShadow: const [BoxShadow(color: Palette.paperShadow, blurRadius: 6, offset: Offset(2, 3))],
          ),
        ),
        if (customer != null)
          ClipOval(
            child: Opacity(
              opacity: earned ? 1 : .25,
              child: Padding(
                padding: EdgeInsets.only(top: size * .1),
                child: CustomerAvatar(
                    characterId: customer.characterId, variant: customer.variant,
                    pose: CustomerPose.happy, height: size * 1.1, animate: false),
              ),
            ),
          ),
        if (!earned) SizedBox.square(dimension: size * .4, child: const CustomPaint(painter: LockPainter())),
      ]),
    );
  }
}
