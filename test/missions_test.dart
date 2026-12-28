import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/features/game/application/game_controller.dart';
import 'package:my_supermarket/features/missions/domain/mission.dart';
import 'package:my_supermarket/features/progression/domain/store_progress.dart';

import 'helpers.dart';

void main() {
  test('at least 100 missions exist and all pass validation', () {
    expect(services.missions.missions.length, greaterThanOrEqualTo(100));
    expect(services.missionValidator.validateAll(services.missions.missions), isEmpty);
  });

  test('every chapter is populated and numbered in order', () {
    final chapters = services.missions.chapters();
    expect(chapters.keys.toList()..sort(), [1, 2, 3, 4, 5, 6, 7]);
    for (var i = 0; i < services.missions.missions.length; i++) {
      expect(services.missions.missions[i].number, i + 1);
    }
  });

  test('validator catches broken missions', () {
    const bad = SupermarketMission(
      number: 3,
      chapter: 1,
      title: 'Bad',
      story: '',
      customerId: 'milo',
      orders: [CustomerOrder('milo', {'teddy': 1, 'unicorn': 2})],
      requiredActivities: [MissionActivity.pay, MissionActivity.shop],
    );
    final issues = services.missionValidator.validate(bad);
    expect(issues.any((i) => i.contains('unknown product unicorn')), isTrue);
    expect(issues.any((i) => i.contains('locked department toys')), isTrue);
    expect(issues.any((i) => i.contains('pay must come after scan')), isTrue);
  });

  for (final mode in AgeMode.values) {
    test('bot completes all missions in ${mode.name} mode, rewards once', () {
      final container = makeContainer();
      addTearDown(container.dispose);
      final c = container.read(gameControllerProvider.notifier);
      c.setAgeMode(mode);
      for (final m in services.missions.missions) {
        expect(c.startMission(m.missionId), isTrue, reason: 'start ${m.missionId}');
        final coinsBefore = c.progress.coins;
        playActiveRun(c);
        final result = c.run!.result!;
        expect(result.coins, m.rewardCoins);
        expect(c.progress.coins, coinsBefore + m.rewardCoins);
        expect(c.progress.completedMissions['${m.number}'], 1, reason: 'reward once for ${m.missionId}');
        c.clearFinishedRun();
        expect(c.run, isNull);
      }
      expect(c.progress.completedNumbers.length, services.missions.missions.length);
      expect(c.progress.unlockedDepartments.length, services.departments.departments.length);
      // No shelf ever went negative or above capacity.
      for (final shelf in c.state.shelves.values) {
        for (final slot in shelf.shelfSlots) {
          expect(slot.quantity, inInclusiveRange(0, shelf.shelfCapacity));
        }
      }
      expect(c.state.warehouse.stock.values.every((v) => v > 0), isTrue);
    });
  }

  test('locked missions cannot start', () {
    final container = makeContainer();
    addTearDown(container.dispose);
    final c = container.read(gameControllerProvider.notifier);
    expect(c.startMission('m005'), isFalse);
    expect(c.startMission('m001'), isTrue);
  });

  test('replaying a mission does not duplicate stickers', () {
    final container = makeContainer();
    addTearDown(container.dispose);
    final c = container.read(gameControllerProvider.notifier);
    c.startMission('m001');
    playActiveRun(c);
    expect(c.run!.result!.sticker, 'thanks_milo');
    c.clearFinishedRun();
    c.startMission('m001');
    playActiveRun(c);
    expect(c.run!.result!.sticker, isNull);
    expect(c.progress.completedMissions['1'], 2);
    expect(c.progress.stickers.where((s) => s == 'thanks_milo').length, 1);
  });
}
