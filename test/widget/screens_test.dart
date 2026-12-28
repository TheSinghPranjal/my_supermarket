import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/features/payment/domain/payment.dart';
import 'package:my_supermarket/app/app.dart';
import 'package:my_supermarket/app/router.dart';
import 'package:my_supermarket/features/game/application/game_controller.dart';
import 'package:my_supermarket/features/game/presentation/run_screen.dart';
import 'package:my_supermarket/features/missions/domain/mission.dart';
import 'package:my_supermarket/features/missions/presentation/mission_briefing.dart';
import 'package:my_supermarket/features/missions/presentation/mission_select_screen.dart';
import 'package:my_supermarket/features/progression/domain/store_progress.dart';
import 'package:my_supermarket/features/shopping/presentation/aisle_scene.dart';

import '../helpers.dart';

const sizes = {'1080p': Size(1920, 1080), 'iphone': Size(1334, 750)};

Future<ProviderContainer> pumpApp(WidgetTester tester, Size size, {String at = '/', ProviderContainer? container}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final c = container ?? makeContainer();
  addTearDown(c.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MySupermarketApp(router: buildRouter(initialLocation: at)),
  ));
  await tester.pump(const Duration(milliseconds: 500));
  return c;
}

/// Plays everything before [level], then that level up to the packing step.
void reachBagging(SupermarketGameController ctl, int level) {
  for (final m in services.missions.missions.where((m) => m.number < level)) {
    if (ctl.state.progress.hasCompleted(m.number)) continue;
    ctl.startMission(m.missionId);
    playActiveRun(ctl);
    ctl.clearFinishedRun();
  }
  ctl.startMission(services.missions.byNumber(level).missionId);
  while (ctl.run!.step!.activity != MissionActivity.bag) {
    playOneStep(ctl);
  }
}

/// Lets toasts, flights and delayed sounds finish so no timers leak.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

Future<void> loadRealFont() async {
  final loader = FontLoader('PatrickHand')..addFont(rootBundle.load('assets/fonts/PatrickHand-Regular.ttf'));
  await loader.load();
}

void main() {
  setUpAll(loadRealFont);
  for (final e in sizes.entries) {
    group('screens @ ${e.key}', () {
      for (final route in ['/', '/missions', '/map', '/store', '/album', '/settings', '/free', '/warehouse',
        '/minigame/sort', '/minigame/clean', '/minigame/claw', '/minigame/popcorn', '/minigame/giftwrap', '/minigame/samples', '/minigame/flowers', '/play']) {
        testWidgets('renders $route', (tester) async {
          await pumpApp(tester, e.value, at: route);
          expect(tester.takeException(), isNull);
          await settle(tester);
        });
      }

      // One mission per activity type, rendered scene by scene.
      final firstFor = <MissionActivity, int>{};
      for (final m in services.missions.missions) {
        for (final a in m.requiredActivities) {
          firstFor.putIfAbsent(a, () => m.number);
        }
      }
      for (final junior in [false, true]) {
        for (final n in firstFor.values.toSet()) {
          testWidgets('plays mission $n ${junior ? 'junior' : 'explorer'} through every scene', (tester) async {
            final c = await pumpApp(tester, e.value, at: '/play');
            final ctl = c.read(gameControllerProvider.notifier);
            if (junior) ctl.setAgeMode(AgeMode.junior);
            // unlock prerequisites so the mission can start
            for (final m in services.missions.missions.where((m) => m.number < n)) {
              ctl.startMission(m.missionId);
              playActiveRun(ctl);
              ctl.clearFinishedRun();
            }
            expect(ctl.startMission(services.missions.byNumber(n).missionId), isTrue);
            var guard = 0;
            while (ctl.run!.result == null) {
              await tester.pump(const Duration(milliseconds: 600));
              expect(tester.takeException(), isNull, reason: 'step ${ctl.run!.step?.activity}');
              playOneStep(ctl);
              expect(++guard, lessThan(60));
            }
            await tester.pump(const Duration(milliseconds: 600));
            expect(find.byType(RewardScene), findsOneWidget);
            expect(tester.takeException(), isNull);
            await settle(tester);
          });
        }
      }
    });
  }

  testWidgets('tapping a product on the shelf puts it in the trolley', (tester) async {
    final c = await pumpApp(tester, const Size(1920, 1080), at: '/play');
    final ctl = c.read(gameControllerProvider.notifier);
    ctl.startMission(services.missions.byNumber(1).missionId);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AisleScene), findsOneWidget);
    final wanted = ctl.run!.session!.shoppingList!.requestedItems.first.productId;
    final name = services.catalog[wanted].name;
    final slot = find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('$name,'));
    expect(slot, findsWidgets);
    await tester.tap(slot.first);
    await tester.pump(const Duration(milliseconds: 800));
    expect(ctl.run!.session!.trolley.quantityOf(wanted), 1);
    expect(ctl.run!.session!.shoppingList!.itemFor(wanted)!.collectedQuantity, 1);
    await settle(tester);
  });

  testWidgets('aisle: fridge opens, trolley items go back, checkout moves on', (tester) async {
    final c = await pumpApp(tester, const Size(1920, 1080), at: '/play');
    final ctl = c.read(gameControllerProvider.notifier);
    ctl.startMission(services.missions.byNumber(1).missionId);
    await tester.pump(const Duration(milliseconds: 600));

    // Checkout is refused until the list is done.
    await tester.tap(find.bySemanticsLabel('Checkout'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AisleScene), findsOneWidget);
    expect(ctl.run!.stepIndex, 0);
    await settle(tester);

    // The left arrow and the tabs both change department.
    await tester.tap(find.bySemanticsLabel('Dairy'));
    await settle(tester);
    expect(ctl.run!.session!.currentDepartment, 'dairy');
    // The fridge stands open; it can be closed and opened again.
    await tester.tap(find.text('Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Tap to open the fridge'));
    await settle(tester);
    expect(find.text('Close'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Next department'));
    await settle(tester);
    expect(ctl.run!.session!.currentDepartment, 'produce');

    final apple = find.bySemanticsLabel(RegExp(r'^Apple, \d+ left'));
    await tester.tap(apple);
    await settle(tester);
    expect(ctl.run!.session!.trolley.itemCount, 1);
    await tester.tap(find.bySemanticsLabel('Put back Apple'));
    await settle(tester);
    expect(ctl.run!.session!.trolley.itemCount, 0);

    await tester.tap(apple);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Checkout'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(ctl.run!.stepIndex > 0 || ctl.run!.finished, isTrue);
    await settle(tester);
  });

  testWidgets('scanning: payment waits until every item is on the receipt', (tester) async {
    final c = await pumpApp(tester, const Size(1920, 1080), at: '/play');
    final ctl = c.read(gameControllerProvider.notifier);
    for (final before in services.missions.missions.where((b) => b.number < 8)) {
      ctl.startMission(before.missionId);
      playActiveRun(ctl);
      ctl.clearFinishedRun();
    }
    ctl.startMission(services.missions.byNumber(8).missionId);
    while (ctl.run!.step!.activity != MissionActivity.scan) {
      playOneStep(ctl);
    }
    await settle(tester);

    await tester.tap(find.bySemanticsLabel('Take payment'));
    await settle(tester);
    expect(ctl.run!.step!.activity, MissionActivity.scan, reason: 'nothing scanned yet');

    // Tap one, drag the other.
    await tester.tap(find.bySemanticsLabel('Scan Carrot'));
    await settle(tester);
    expect(ctl.run!.checkout!.scannedItems.single.productId, 'carrot');
    final milk = tester.getCenter(find.bySemanticsLabel('Scan Milk'));
    final scanner = tester.getCenter(find.byWidgetPredicate((w) => w is DragTarget));
    await tester.dragFrom(milk, scanner - milk);
    await settle(tester);
    expect(ctl.run!.checkout!.allScanned, isTrue);

    await tester.tap(find.bySemanticsLabel('Take payment'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(ctl.run!.step!.activity, MissionActivity.pay);
    await settle(tester);
  });

  testWidgets('bagging: items are dragged to their bag, then handed over', (tester) async {
    final c = await pumpApp(tester, const Size(1920, 1080), at: '/play');
    final ctl = c.read(gameControllerProvider.notifier);
    reachBagging(ctl, 10);
    await settle(tester);
    Future<void> drag(String item, String bag) async {
      final from = tester.getCenter(find.bySemanticsLabel(item));
      await tester.dragFrom(from, tester.getCenter(find.byKey(ValueKey(bag))) - from);
      await settle(tester);
    }

    await drag('Apple', 'cold_0');
    expect(ctl.run!.bagging!.unpacked, hasLength(3), reason: 'an apple is not cold food');
    await drag('Apple', 'fresh_0');
    expect(ctl.run!.bagging!.unpacked, hasLength(2));
    await tester.tap(find.bySemanticsLabel('Take out Apple'));
    await settle(tester);
    expect(ctl.run!.bagging!.unpacked, hasLength(3));

    await tester.tap(find.bySemanticsLabel('Hand over'));
    await settle(tester);
    expect(ctl.run!.step!.activity, MissionActivity.bag, reason: 'not packed yet');

    await tester.tap(find.bySemanticsLabel('Help me'));
    await settle(tester);
    expect(ctl.run!.bagging!.allBagged, isTrue);
    await tester.tap(find.bySemanticsLabel('Hand over'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(ctl.run!.bagging!.handedOver, isTrue);
    await settle(tester);
  });

  // Level 10 once overflowed on phones with a notch; 73 has four bags and 103
  // the longest list. An overflow fails the test by itself.
  for (final (size, ratio, left) in [
    (const Size(2622, 1206), 3.0, 62.0),
    (const Size(1792, 828), 2.0, 48.0),
    (const Size(1334, 750), 2.0, 0.0),
    (const Size(2048, 1536), 2.0, 0.0),
  ]) {
    testWidgets('bagging: nothing overflows on ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      final c = await pumpApp(tester, size, at: '/play');
      final notch = FakeViewPadding(left: left * ratio, right: left * ratio, bottom: left == 0 ? 0 : 21 * ratio);
      tester.view
        ..devicePixelRatio = ratio
        ..padding = notch
        ..viewPadding = notch;
      final ctl = c.read(gameControllerProvider.notifier);
      for (final level in [10, 73, 103]) {
        reachBagging(ctl, level);
        await settle(tester);
        final screen = Offset.zero & size / ratio;
        for (final u in ctl.run!.bagging!.units) {
          final card = tester.getRect(find.byKey(ValueKey(u.unitId)));
          expect(screen.contains(card.topLeft) && screen.contains(card.bottomRight), isTrue, reason: 'level $level ${u.unitId}');
        }
        ctl.bagHelp();
        await settle(tester);
        playActiveRun(ctl);
        await settle(tester);
        ctl.clearFinishedRun();
      }
      await settle(tester);
    });
  }

  testWidgets('payment: Thank you finishes it, coins can be counted and taken back', (tester) async {
    final c = await pumpApp(tester, const Size(1920, 1080), at: '/play');
    final ctl = c.read(gameControllerProvider.notifier);
    void payStep(PaymentMethod method) {
      final m = services.missions.missions.firstWhere(
          (m) => m.requiredActivities.contains(MissionActivity.pay) && m.paymentMethod == method);
      for (final before in services.missions.missions.where((b) => b.number < m.number)) {
        ctl.startMission(before.missionId);
        playActiveRun(ctl);
        ctl.clearFinishedRun();
      }
      ctl.startMission(m.missionId);
      while (ctl.run!.step!.activity != MissionActivity.pay) {
        playOneStep(ctl);
      }
    }

    payStep(PaymentMethod.auto);
    await settle(tester);
    expect(find.text('The customer has paid successfully!'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Thank you!'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(ctl.run!.finished || ctl.run!.step!.activity != MissionActivity.pay, isTrue);
    await settle(tester);
    ctl.clearFinishedRun();

    payStep(PaymentMethod.coins);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Done'));
    await settle(tester);
    expect(ctl.run!.step!.activity, MissionActivity.pay, reason: 'not paid yet');
    await tester.tap(find.bySemanticsLabel('Pay 1').first);
    await settle(tester);
    expect(ctl.run!.payment!.amountGiven, 1);
    await tester.tap(find.bySemanticsLabel('Take one back'));
    await settle(tester);
    expect(ctl.run!.payment!.amountGiven, 0);
    await tester.tap(find.bySemanticsLabel('Help me'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Done'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(ctl.run!.finished || ctl.run!.step!.activity != MissionActivity.pay, isTrue);
    await settle(tester);
  });

  testWidgets('settings gear asks for the grown-up gate', (tester) async {
    await pumpApp(tester, const Size(1920, 1080));
    await tester.tap(find.bySemanticsLabel('Settings for grown-ups'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Grown-ups only'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Grown-ups only'), findsNothing);
    await settle(tester);
  });

  testWidgets('every level popup lays out, and Not now closes it', (tester) async {
    for (final size in sizes.values) {
      final c = await pumpApp(tester, size, at: '/missions');
      for (final junior in [false, true]) {
        c.read(gameControllerProvider.notifier).setAgeMode(junior ? AgeMode.junior : AgeMode.explorer);
        for (final m in services.missions.missions) {
          MissionBriefing.show(tester.element(find.byType(MissionSelectScreen)), m);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: 'level ${m.number}');
          await tester.tap(find.bySemanticsLabel(m.number.isEven ? 'Not now' : 'Close').last);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.byType(MissionBriefing), findsNothing);
        }
      }
      await settle(tester);
    }
  });

  testWidgets('level complete: Next level starts it, Home and Shop again leave', (tester) async {
    final c = await pumpApp(tester, const Size(1920, 1080), at: '/play');
    final ctl = c.read(gameControllerProvider.notifier);
    Future<void> finish(void Function() start) async {
      start();
      playActiveRun(ctl);
      await settle(tester);
      expect(find.byType(RewardScene), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await finish(() => ctl.startMission(services.missions.byNumber(1).missionId));
    expect(find.text('Level 1 Complete!'), findsOneWidget);
    expect(find.text('+${ctl.run!.result!.coins} Happy Coins'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Next level'));
    await settle(tester);
    expect(ctl.run!.missionId, services.missions.byNumber(2).missionId);
    ctl.abandonRun();

    await finish(() => ctl.startFreePlay('bella'));
    await tester.tap(find.bySemanticsLabel('Shop again'));
    await settle(tester);
    expect(ctl.run, isNull);
    expect(find.byType(RewardScene), findsNothing);
  });

  testWidgets('home Play opens mission select and briefing starts a run', (tester) async {
    final c = await pumpApp(tester, const Size(1920, 1080));
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('1').first);
    await tester.pump(); // the popup starts to fade in
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.bySemanticsLabel("Let's go!"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(c.read(gameControllerProvider).run, isNotNull);
    expect(find.byType(AisleScene), findsOneWidget);
    await settle(tester);
  });
}
