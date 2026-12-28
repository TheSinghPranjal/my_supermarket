import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/audio/audio_manager.dart';
import '../../../core/sketch/palette.dart';
import '../../../core/sketch/sketch.dart';
import '../../../shared/art/scene_art.dart';
import '../../../shared/widgets/scene.dart';
import '../../../shared/widgets/sketch_icons.dart';
import '../../../shared/widgets/sketch_ui.dart';
import '../../bagging/presentation/bagging_scene.dart';
import '../../checkout/presentation/checkout_scene.dart';
import '../../delivery/presentation/delivery_scene.dart';
import '../../minigames/presentation/minigames.dart';
import '../../missions/domain/mission.dart';
import '../../payment/presentation/payment_scene.dart';
import '../../shelves/presentation/restock_scene.dart';
import '../../shopping/presentation/aisle_scene.dart';
import '../../weighing/presentation/weighing_scene.dart';
import '../application/game_controller.dart';
import 'reward_scene.dart';

export 'reward_scene.dart';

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
