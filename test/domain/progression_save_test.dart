import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/core/storage/save_game_manager.dart';
import 'package:my_supermarket/features/game/application/game_controller.dart';
import 'package:my_supermarket/features/missions/domain/mission.dart';
import 'package:my_supermarket/features/progression/domain/progression_services.dart';
import 'package:my_supermarket/features/progression/domain/store_progress.dart';
import 'package:my_supermarket/features/shopping/domain/services/shopping_services.dart';

import '../helpers.dart';

void main() {
  final prog = services.progression;

  test('departments unlock progressively', () {
    expect(services.departments.isUnlocked('drinks', 19), isFalse);
    expect(services.departments.isUnlocked('drinks', 20), isTrue);
    final (p, fresh) = prog.refreshUnlocks(const StoreProgress(completedMissions: {'20': 1}));
    expect(fresh.map((d) => d.departmentId), ['drinks']);
    expect(p.unlockedDepartments, contains('drinks'));
  });

  test('upgrades need coins and stars and change capacity', () {
    var p = const StoreProgress(coins: 100, stars: 50);
    expect(prog.canBuy(const StoreProgress(), 'bigger_fruit'), PurchaseOutcome.notEnoughCoins);
    expect(prog.canBuy(const StoreProgress(coins: 999), 'second_floor'), PurchaseOutcome.needMoreStars);
    (p, _) = prog.buy(p, 'bigger_fruit');
    expect(p.coins, 70);
    expect(prog.buy(p, 'bigger_fruit').$2, PurchaseOutcome.alreadyOwned);
    final shelf = services.layout.shelves['produce_1']!;
    expect(prog.capacityFor(shelf, p.storeUpgrades), 8);
  });

  test('decorations are visible in the store look; floors are exclusive', () {
    var p = const StoreProgress(coins: 200);
    (p, _) = prog.buy(p, 'balloons');
    (p, _) = prog.buy(p, 'floor_checker');
    (p, _) = prog.buy(p, 'floor_wood');
    final look = prog.lookFor(p);
    expect(look.balloons, isTrue);
    expect(look.floorStyle, 2);
    p = prog.applyDecoration(p, 'balloons', false);
    expect(prog.lookFor(p).balloons, isFalse);
  });

  test('badges are awarded once', () {
    final (p, b) = services.rewards.checkBadges(const StoreProgress(stats: {'missions': 1, 'scans': 1}));
    expect(b, containsAll(['first_trip', 'checkout_helper']));
    expect(services.rewards.checkBadges(p).$2, isEmpty);
  });

  test('save round-trip restores the exact shopping session', () {
    final store = MemorySaveStore();
    final c1 = makeContainer(store: store);
    final ctl = c1.read(gameControllerProvider.notifier);
    ctl.startMission('m001');
    final apple = services.catalog['apple'];
    final idx = ctl.state.shelves[apple.defaultShelfId]!.slotIndexOf('apple');
    expect(ctl.pickFromShelf(apple.defaultShelfId, idx), PickOutcome.listComplete);
    final mgr = c1.read(saveGameManagerProvider);
    final encoded = mgr.encode(ctl.state);
    store.data[SaveGameManager.key] = encoded;
    c1.dispose();

    final c2 = makeContainer(store: store);
    addTearDown(c2.dispose);
    final restored = c2.read(gameControllerProvider);
    expect(restored.run!.missionId, 'm001');
    expect(restored.run!.step!.activity, MissionActivity.shop);
    expect(restored.run!.session!.trolley.quantityOf('apple'), 1);
    expect(restored.run!.session!.shoppingList!.isComplete, isTrue);
    expect(restored.shelves[apple.defaultShelfId]!.shelfSlots[idx].quantity, 5);
  });

  test('corrupt saves start fresh and keep a backup', () {
    final store = MemorySaveStore()..data[SaveGameManager.key] = '{not json';
    final mgr = SaveGameManager(store, services);
    final s = mgr.load();
    expect(s.run, isNull);
    expect(store.data[SaveGameManager.backupKey], '{not json');
  });

  test('abandoning a mission returns unpaid items to the shelf', () {
    final c = makeContainer();
    addTearDown(c.dispose);
    final ctl = c.read(gameControllerProvider.notifier);
    ctl.startMission('m001');
    final apple = services.catalog['apple'];
    final idx = ctl.state.shelves[apple.defaultShelfId]!.slotIndexOf('apple');
    ctl.pickFromShelf(apple.defaultShelfId, idx);
    ctl.abandonRun();
    expect(ctl.run, isNull);
    expect(ctl.state.shelves[apple.defaultShelfId]!.shelfSlots[idx].quantity, 6);
  });

  test('free play runs the full pipeline and gives coins', () {
    final c = makeContainer();
    addTearDown(c.dispose);
    final ctl = c.read(gameControllerProvider.notifier);
    ctl.startFreePlay('ollie');
    playActiveRun(ctl);
    expect(ctl.run!.result!.coins, greaterThan(0));
    expect(ctl.progress.stat('customers'), 1);
  });
}
