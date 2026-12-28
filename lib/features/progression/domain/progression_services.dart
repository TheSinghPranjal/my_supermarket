import 'package:flutter/painting.dart' show Color;


import '../../../core/sketch/palette.dart';
import '../../../shared/art/store_look.dart';
import '../../departments/domain/department.dart';
import '../../departments/domain/department_manager.dart';
import '../../missions/domain/mission.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../shelves/data/shelf_layout_data.dart';
import '../../shelves/domain/entities/shelf.dart';
import '../../trolley/domain/trolley.dart';
import '../data/progression_data.dart';
import 'store_progress.dart';

enum PurchaseOutcome { bought, notEnoughCoins, needMoreStars, alreadyOwned, unknown }

/// Department unlocks, upgrades and decorations.
class StoreProgressionManager {
  const StoreProgressionManager(this.departments);
  final DepartmentManager departments;

  static final _all = {for (final i in [...storeUpgrades, ...storeDecorations]) i.id: i};
  StoreItem? item(String id) => _all[id];

  /// Recomputes unlocked departments; returns (progress, newly unlocked).
  (StoreProgress, List<Department>) refreshUnlocks(StoreProgress p) {
    final open = departments.unlocked(p.highestCompleted).map((d) => d.departmentId).toSet();
    final fresh = open.difference(p.unlockedDepartments);
    return (
      p.copyWith(unlockedDepartments: {...p.unlockedDepartments, ...open}),
      [for (final id in fresh) departments[id]],
    );
  }

  PurchaseOutcome canBuy(StoreProgress p, String id) {
    final it = _all[id];
    if (it == null) return PurchaseOutcome.unknown;
    final owned = it.kind == UpgradeKind.upgrade ? p.storeUpgrades : p.decorationItems;
    if (owned.contains(id)) return PurchaseOutcome.alreadyOwned;
    if (p.stars < it.starsNeeded) return PurchaseOutcome.needMoreStars;
    if (p.coins < it.cost) return PurchaseOutcome.notEnoughCoins;
    return PurchaseOutcome.bought;
  }

  (StoreProgress, PurchaseOutcome) buy(StoreProgress p, String id) {
    final ok = canBuy(p, id);
    if (ok != PurchaseOutcome.bought) return (p, ok);
    final it = _all[id]!;
    var next = p.copyWith(coins: p.coins - it.cost);
    if (it.kind == UpgradeKind.upgrade) {
      next = next.copyWith(storeUpgrades: {...p.storeUpgrades, id});
    } else {
      next = applyDecoration(next.copyWith(decorationItems: {...p.decorationItems, id}), id, true);
    }
    return (next, PurchaseOutcome.bought);
  }

  /// A free decoration from a "decorate" mission.
  StoreProgress grantDecoration(StoreProgress p, String id) =>
      applyDecoration(p.copyWith(decorationItems: {...p.decorationItems, id}), id, true);

  /// Shows or hides an owned decoration. Floors and shelf paints are exclusive.
  StoreProgress applyDecoration(StoreProgress p, String id, bool on) {
    if (!p.decorationItems.contains(id)) return p;
    if (id.startsWith('floor_')) {
      return p.copyWith(floorStyle: on ? (id == 'floor_checker' ? 1 : 2) : 0);
    }
    if (id.startsWith('shelf_')) {
      return p.copyWith(shelfPaint: on ? id.substring(6) : 'wood');
    }
    final placed = {...p.placedDecorations};
    on ? placed.add(id) : placed.remove(id);
    return p.copyWith(placedDecorations: placed);
  }

  bool isDecorationOn(StoreProgress p, String id) {
    if (id == 'floor_checker') return p.floorStyle == 1;
    if (id == 'floor_wood') return p.floorStyle == 2;
    if (id.startsWith('shelf_')) return p.shelfPaint == id.substring(6);
    return p.placedDecorations.contains(id);
  }

  StoreLook lookFor(StoreProgress p) => StoreLook(
        floorStyle: p.floorStyle,
        shelfPaint: switch (p.shelfPaint) {
          'mint' => const Color(0xFF9FCDB5),
          'lilac' => Palette.purple,
          _ => Palette.wood,
        },
        flowers: p.placedDecorations.contains('flowers'),
        balloons: p.placedDecorations.contains('balloons'),
        bunting: p.placedDecorations.contains('bunting'),
        windowStars: p.placedDecorations.contains('window_stars'),
        seasonal: p.placedDecorations.contains('seasonal'),
        welcomeMat: p.placedDecorations.contains('welcome_mat'),
        secondFloor: p.storeUpgrades.contains('second_floor'),
        secondCheckout: p.storeUpgrades.contains('second_checkout'),
        biggerWarehouse: p.storeUpgrades.contains('bigger_warehouse'),
        biggerShelves: p.storeUpgrades.contains('bigger_shelves'),
        bigTrolley: p.storeUpgrades.contains('big_trolley'),
        biggerFridge: p.storeUpgrades.contains('bigger_fridge'),
      );

  /// Per-slot capacity for a shelf given the owned upgrades.
  int capacityFor(Shelf shelf, Set<String> upgrades) {
    var cap = baseSlotCapacity;
    final d = departments.byId(shelf.departmentId);
    final cold = d != null && (d.fixture == DepartmentFixture.fridge || d.fixture == DepartmentFixture.freezer);
    if (cold && upgrades.contains('bigger_fridge')) cap += 2;
    if (!cold && upgrades.contains('bigger_shelves')) cap += 2;
    if (shelf.departmentId == 'produce' && upgrades.contains('bigger_fruit')) cap += 2;
    if (shelf.departmentId == 'bakery' && upgrades.contains('bigger_bakery')) cap += 2;
    return cap;
  }

  int trolleyCapacity(Set<String> upgrades) =>
      upgrades.contains('big_trolley') ? bigTrolleyCapacity : defaultTrolleyCapacity;

  int boxSize(Set<String> upgrades) => upgrades.contains('bigger_warehouse') ? 8 : 6;
}

class RewardResult {
  const RewardResult({
    required this.coins,
    required this.stars,
    this.sticker,
    this.newBadges = const [],
    this.newDepartments = const [],
    this.firstTime = false,
  });
  final int coins;
  final int stars;
  final String? sticker;
  final List<String> newBadges;
  final List<Department> newDepartments;
  final bool firstTime;
}

/// Awards coins, stars, stickers and badges. Callers guarantee each run is
/// rewarded once (MissionRun.rewardGranted).
class RewardManager {
  const RewardManager(this.progression);
  final StoreProgressionManager progression;

  (StoreProgress, RewardResult) completeMission(StoreProgress p, SupermarketMission m) {
    final first = !p.hasCompleted(m.number);
    var next = p.copyWith(
      coins: p.coins + m.rewardCoins,
      stars: p.stars + m.rewardStars,
      completedMissions: {...p.completedMissions, '${m.number}': (p.completedMissions['${m.number}'] ?? 0) + 1},
    );
    String? sticker;
    if (first) {
      sticker = 'thanks_${m.customerId}';
      if (!next.stickers.contains(sticker)) {
        next = next.copyWith(stickers: {...next.stickers, sticker});
      } else {
        sticker = null;
      }
    }
    next = next.addStat('missions');
    final (unlocked, fresh) = progression.refreshUnlocks(next);
    final (withBadges, badges) = checkBadges(unlocked);
    return (
      withBadges,
      RewardResult(
        coins: m.rewardCoins,
        stars: m.rewardStars,
        sticker: sticker,
        newBadges: badges,
        newDepartments: fresh,
        firstTime: first,
      ),
    );
  }

  /// Free-play rewards: a few coins for each happy customer, no stars.
  StoreProgress freePlayReward(StoreProgress p, int units) =>
      p.copyWith(coins: p.coins + 1 + units ~/ 2).addStat('customers');

  (StoreProgress, List<String>) checkBadges(StoreProgress p) {
    final rules = <String, bool>{
      'first_trip': p.stat('missions') >= 1,
      'fruit_expert': p.stat('produce_picked') >= 30,
      'bakery_helper': p.stat('bakery_picked') >= 15,
      'checkout_helper': p.stat('scans') >= 1,
      'bag_packer': p.stat('orders_bagged') >= 10,
      'shelf_organizer': p.stat('restocked') >= 1,
      'super_stocker': p.stat('restocked') >= 100,
      'scale_star': p.stat('weighed') >= 10,
      'coin_counter': p.stat('payments') >= 10,
      'hero': p.stat('missions') + p.stat('customers') >= 50,
    };
    final fresh = [
      for (final e in rules.entries)
        if (e.value && !p.badges.contains(e.key)) e.key,
    ];
    return fresh.isEmpty ? (p, fresh) : (p.copyWith(badges: {...p.badges, ...fresh}), fresh);
  }

  static String statForCategory(ProductCategory c) => switch (c) {
        ProductCategory.fruit || ProductCategory.vegetable => 'produce_picked',
        ProductCategory.bakery => 'bakery_picked',
        _ => 'other_picked',
      };
}
