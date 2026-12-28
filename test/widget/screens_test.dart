import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/app/app.dart';
import 'package:my_supermarket/app/router.dart';
import 'package:my_supermarket/features/game/application/game_controller.dart';
import 'package:my_supermarket/features/game/presentation/run_screen.dart';
import 'package:my_supermarket/features/missions/domain/mission.dart';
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

  testWidgets('home Play opens mission select and briefing starts a run', (tester) async {
    final c = await pumpApp(tester, const Size(1920, 1080));
    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('1').first);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text("Let's go!"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(c.read(gameControllerProvider).run, isNotNull);
    expect(find.byType(AisleScene), findsOneWidget);
    await settle(tester);
  });
}
