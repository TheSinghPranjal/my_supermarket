import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/save_game_manager.dart';
import '../../bagging/domain/bagging.dart';
import '../../checkout/domain/checkout.dart';
import '../../missions/domain/mission.dart';
import '../../payment/domain/payment.dart';
import '../../products/domain/entities/product_definition.dart';
import '../../progression/domain/progression_services.dart';
import '../../progression/domain/store_progress.dart';
import '../../shelves/domain/services/shelf_inventory_service.dart';
import '../../shopping/domain/entities/shopping_session.dart';
import '../../shopping/domain/services/shopping_services.dart';
import '../../trolley/domain/trolley.dart';
import '../../warehouse/domain/warehouse.dart';
import '../../weighing/domain/weighing.dart';
import '../domain/game_state.dart';
import 'game_services.dart';

final gameServicesProvider = Provider<GameServices>((ref) => GameServices.standard());

/// Overridden in main() with a Hive-backed manager and in tests with memory.
final saveGameManagerProvider = Provider<SaveGameManager>(
    (ref) => SaveGameManager(MemorySaveStore(), ref.watch(gameServicesProvider)));

final gameControllerProvider =
    NotifierProvider<SupermarketGameController, GameState>(SupermarketGameController.new);

enum QuickRestockOutcome { fromBackroom, fromTruck, notNeeded, invalid }

enum SortOutcome { correct, wrong, alreadySorted }

/// Single writer of [GameState]. Widgets call these intents and rebuild from
/// selected slices. Every successful action schedules a save.
class SupermarketGameController extends Notifier<GameState> {
  late GameServices s;
  late SaveGameManager _save;
  var _seq = DateTime.now().millisecondsSinceEpoch;

  @override
  GameState build() {
    s = ref.watch(gameServicesProvider);
    _save = ref.watch(saveGameManagerProvider);
    return _save.load();
  }

  String _id(String prefix) => '$prefix${_seq++}';

  void _set(GameState next) {
    state = next;
    _save.scheduleSave(next);
  }

  void _setRun(MissionRun run) => _set(state.copyWith(run: run));

  MissionRun? get run => state.run;
  StoreProgress get progress => state.progress;
  bool get _explorer => !progress.isJunior;

  // =========================================================== RUNS
  /// Starts [missionId], applying setup so it is always completable.
  bool startMission(String missionId) {
    final m = s.missions.byId(missionId);
    if (m == null || !s.missions.isUnlocked(m, progress.completedNumbers)) return false;
    final orders = [
      for (final o in m.orders)
        CustomerOrder(o.customerId, progress.isJunior ? s.lists.trimForJunior(o.items) : o.items),
    ];
    var run = MissionRun(
      runId: _id('run'),
      missionId: m.missionId,
      orders: orders,
      steps: s.missions.planSteps(m.requiredActivities, orders.length),
      paymentMethod: m.paymentMethod,
    );
    var next = state.copyWith(run: run);
    next = _ensureStockFor(next, orders);
    _set(next);
    _enterStep();
    return true;
  }

  /// Free Shopping: one customer, no list, choose any payment.
  void startFreePlay(String customerId) {
    final run = MissionRun(
      runId: _id('free'),
      missionId: null,
      orders: [CustomerOrder(customerId, const {})],
      steps: const [
        RunStep(MissionActivity.shop),
        RunStep(MissionActivity.scan),
        RunStep(MissionActivity.pay),
        RunStep(MissionActivity.bag),
      ],
    );
    _set(state.copyWith(run: run));
    _enterStep();
  }

  /// Leaves the current run. Unpaid trolley items go back to their shelves.
  void abandonRun() {
    final r = run;
    if (r == null) return;
    var next = state;
    final session = r.session;
    final paid = r.payment?.completed ?? false;
    if (session != null && !paid && r.result == null) {
      var shelves = next.shelves;
      var wh = next.warehouse;
      for (final e in session.trolley.collectedProducts.entries) {
        for (var i = 0; i < e.value; i++) {
          final back = s.shelfInventory.returnItem(shelves, wh, s.catalog[e.key]);
          shelves = back.shelves;
          wh = back.warehouse ?? wh;
        }
      }
      next = next.copyWith(shelves: shelves, warehouse: wh);
    }
    _set(next.copyWith(clearRun: true));
  }

  /// Called by the reward screen once the child is done celebrating.
  void clearFinishedRun() {
    if (run?.result != null || (run?.finished ?? false)) _set(state.copyWith(clearRun: true));
  }

  /// Makes sure every requested product can be found (shelf + backroom).
  GameState _ensureStockFor(GameState g, List<CustomerOrder> orders) {
    final need = <String, int>{};
    for (final o in orders) {
      o.items.forEach((k, v) => need[k] = (need[k] ?? 0) + v);
    }
    var wh = g.warehouse;
    for (final e in need.entries) {
      final onShelf = s.shelfInventory.stockOf(g.shelves, s.catalog[e.key]);
      final have = onShelf + (wh.stock[e.key] ?? 0);
      if (have < e.value) wh = wh.addStock(e.key, e.value - have);
    }
    return g.copyWith(warehouse: wh);
  }

  /// Prepares state for the current step (checkout, bags, truck…).
  void _enterStep() {
    final r = run;
    if (r == null) return;
    final step = r.step;
    if (step == null) {
      _finishRun();
      return;
    }
    final m = r.missionId == null ? null : s.missions.byId(r.missionId!);
    final order = r.order;
    final trolleyCap = s.progression.trolleyCapacity(progress.storeUpgrades);
    switch (step.activity) {
      case MissionActivity.shop:
        final newCustomer = r.session == null || r.session!.customerId != order?.customerId ||
            r.session!.status == SessionStatus.finished;
        if (newCustomer && order != null) {
          final list = r.isFreePlay ? null : s.lists.create(_id('list'), order.customerId, order.items);
          var dept = 'produce';
          if (list != null && list.requestedItems.isNotEmpty) {
            dept = s.departments.forProduct(s.catalog[list.requestedItems.first.productId]).departmentId;
          }
          _setRun(r.copyWith(
            session: ShoppingSession(
              sessionId: _id('session'),
              customerId: order.customerId,
              shoppingList: list,
              trolley: ShoppingTrolley(trolleyId: _id('trolley'), capacity: trolleyCap),
              currentDepartment: dept,
            ),
            weighing: const WeighingState(),
            clearCheckout: true,
          ));
        }
      case MissionActivity.weigh:
        final t = r.session?.trolley;
        if (t == null || s.scale.itemsToWeigh(t).isEmpty) {
          _advance();
        }
      case MissionActivity.scan:
        final session = r.session;
        if (session == null) return _advance();
        if (r.checkout == null || r.checkout!.shoppingSessionId != session.sessionId) {
          final needWeigh = r.steps.any((x) => x.activity == MissionActivity.weigh && x.orderIndex == step.orderIndex);
          _setRun(r.copyWith(
              checkout: s.checkout.start(_id('checkout'), session.sessionId, session.trolley,
                  weighed: r.weighing.weighed, requireWeighing: needWeigh)));
        }
      case MissionActivity.pay:
        final c = r.checkout;
        if (c == null) return _advance();
        if (r.payment == null && r.paymentMethod != null) {
          _setRun(r.copyWith(payment: s.payments.start(r.paymentMethod!, c.subtotal(s.catalog))));
        }
      case MissionActivity.bag:
        final c = r.checkout;
        if (c == null) return _advance();
        if (r.bagging == null) _setRun(r.copyWith(bagging: s.bagging.start(c.units)));
      case MissionActivity.giftWrap:
        final count = m?.hasShopping == true ? 1 : (m?.taskCount ?? 1);
        _setRun(r.copyWith(task: TaskState(target: count < 1 ? 1 : count)));
      case MissionActivity.delivery:
        final shelf = state.shelves[m?.restockShelfId];
        if (shelf == null) return _advance();
        var shelves = s.shelfInventory.drain(state.shelves, shelf.shelfId, leave: 1);
        final deficit = s.shelfInventory.deficit(shelves[shelf.shelfId]!);
        final wh = s.warehouse.scheduleDelivery(state.warehouse, deficit, s.catalog,
            boxSize: s.progression.boxSize(progress.storeUpgrades));
        final boxes = wh.boxes.where((b) => b.state != BoxState.opened).length;
        _set(state.copyWith(
            shelves: shelves, warehouse: wh, run: r.copyWith(task: TaskState(target: boxes))));
      case MissionActivity.restock:
        final shelf = state.shelves[m?.restockShelfId];
        if (shelf == null) return _advance();
        var shelves = state.shelves;
        final prevIsDelivery = r.stepIndex > 0 && r.steps[r.stepIndex - 1].activity == MissionActivity.delivery;
        if (!prevIsDelivery) shelves = s.shelfInventory.drain(shelves, shelf.shelfId, leave: 1);
        final deficit = s.shelfInventory.deficit(shelves[shelf.shelfId]!);
        var wh = state.warehouse;
        for (final e in deficit.entries) {
          final have = wh.stock[e.key] ?? 0;
          if (have < e.value) wh = wh.addStock(e.key, e.value - have);
        }
        final units = deficit.values.fold(0, (a, b) => a + b);
        if (units == 0) return _advance();
        _set(state.copyWith(shelves: shelves, warehouse: wh, run: r.copyWith(task: TaskState(target: units))));
      case MissionActivity.sort:
        _setRun(r.copyWith(task: TaskState(target: m?.taskProducts.length ?? 0)));
      case MissionActivity.clean:
      case MissionActivity.claw:
      case MissionActivity.popcorn:
      case MissionActivity.samples:
      case MissionActivity.flowers:
        _setRun(r.copyWith(task: TaskState(target: (m?.taskCount ?? 1).clamp(1, 20))));
      case MissionActivity.decorate:
        _setRun(r.copyWith(task: const TaskState(target: 1)));
    }
  }

  void _advance() {
    final r = run;
    if (r == null) return;
    final next = r.copyWith(stepIndex: r.stepIndex + 1, task: const TaskState());
    // A new customer in the queue starts fresh at the shop step.
    final nextStep = next.step;
    final newOrder = nextStep != null && nextStep.orderIndex != r.orderIndex;
    final cleared = newOrder
        ? MissionRun(
            runId: next.runId,
            missionId: next.missionId,
            orders: next.orders,
            steps: next.steps,
            stepIndex: next.stepIndex,
            paymentMethod: next.paymentMethod,
            satisfaction: next.satisfaction,
          )
        : next;
    _setRun(cleared);
    _enterStep();
  }

  bool _isStep(MissionActivity a) => run?.step?.activity == a;

  void _happier([int by = 5]) {
    final r = run;
    if (r != null) _setRun(r.copyWith(satisfaction: s.customers.raiseSatisfaction(r.satisfaction, by)));
  }

  void _finishRun() {
    final r = run;
    if (r == null || r.rewardGranted) return;
    if (r.isFreePlay) {
      final units = r.checkout?.units.length ?? 0;
      final p = s.rewards.freePlayReward(progress, units);
      final (withBadges, badges) = s.rewards.checkBadges(p);
      _set(state.copyWith(
        progress: withBadges,
        run: r.copyWith(
            rewardGranted: true,
            satisfaction: 100,
            result: RunResult(coins: withBadges.coins - progress.coins, stars: 0, badges: badges)),
      ));
      return;
    }
    final m = s.missions.byId(r.missionId!)!;
    final (p, reward) = s.rewards.completeMission(progress, m);
    _set(state.copyWith(
      progress: p,
      run: r.copyWith(
        rewardGranted: true,
        satisfaction: 100,
        result: RunResult(
          coins: reward.coins,
          stars: reward.stars,
          sticker: reward.sticker,
          badges: reward.newBadges,
          departments: [for (final d in reward.newDepartments) d.departmentId],
          firstTime: reward.firstTime,
        ),
      ),
    ));
  }

  // ======================================================= SHOPPING
  void selectDepartment(String departmentId) {
    final r = run;
    if (r?.session == null) return;
    _setRun(r!.copyWith(session: r.session!.copyWith(department: departmentId)));
  }

  PickOutcome pickFromShelf(String shelfId, int slotIndex) {
    final r = run;
    final session = r?.session;
    if (r == null || session == null || !_isStep(MissionActivity.shop)) return PickOutcome.invalid;
    final res = s.shopping.pick(state.shelves, session, shelfId, slotIndex);
    if (!res.accepted) return res.outcome;
    var p = progress.addStat(RewardManager.statForCategory(s.catalog[res.productId!].category));
    _set(state.copyWith(
      shelves: res.shelves,
      progress: p,
      run: r.copyWith(session: res.session, satisfaction: s.customers.raiseSatisfaction(r.satisfaction, 3)),
    ));
    return res.outcome;
  }

  bool returnFromTrolley(String productId) {
    final r = run;
    final session = r?.session;
    if (r == null || session == null || !_isStep(MissionActivity.shop)) return false;
    final res = s.shopping.returnToShelf(state.shelves, state.warehouse, session, productId, s.catalog);
    if (!res.ok) return false;
    _set(state.copyWith(shelves: res.shelves, warehouse: res.warehouse, run: r.copyWith(session: res.session)));
    return true;
  }

  /// Tapping an empty slot: refill it from the backroom, or call the helper
  /// truck. This keeps every list completable.
  QuickRestockOutcome quickRestockSlot(String shelfId, int slotIndex) {
    final shelf = state.shelves[shelfId];
    if (shelf == null || slotIndex < 0 || slotIndex >= shelf.shelfSlots.length) {
      return QuickRestockOutcome.invalid;
    }
    final slot = shelf.shelfSlots[slotIndex];
    final need = shelf.shelfCapacity - slot.quantity;
    if (need <= 0) return QuickRestockOutcome.notNeeded;
    var wh = state.warehouse;
    var outcome = QuickRestockOutcome.fromBackroom;
    if ((wh.stock[slot.productId] ?? 0) < need) {
      wh = wh.addStock(slot.productId, need - (wh.stock[slot.productId] ?? 0));
      outcome = QuickRestockOutcome.fromTruck;
    }
    var shelves = state.shelves;
    final p = s.catalog[slot.productId];
    for (var i = 0; i < need; i++) {
      final res = s.shelfRestock.restock(shelves, wh, shelfId, slotIndex, p);
      if (!res.ok) break;
      shelves = res.shelves;
      wh = res.warehouse!;
    }
    _set(state.copyWith(shelves: shelves, warehouse: wh));
    return outcome;
  }

  bool finishShopping() {
    final session = run?.session;
    if (session == null || !_isStep(MissionActivity.shop) || !session.canCheckout) return false;
    _setRun(run!.copyWith(session: session.copyWith(status: SessionStatus.readyForCheckout)));
    _advance();
    return true;
  }

  // ======================================================= WEIGHING
  WeighOutcome placeOnScale(String productId) {
    final r = run;
    if (r?.session == null || !_isStep(MissionActivity.weigh)) return WeighOutcome.nothing;
    final res = s.scale.place(r!.weighing, r.session!.trolley, productId);
    if (res.outcome == WeighOutcome.placed) _setRun(r.copyWith(weighing: res.state));
    return res.outcome;
  }

  void takeOffScale(String productId) {
    final r = run;
    if (r == null || !_isStep(MissionActivity.weigh)) return;
    final res = s.scale.takeOff(r.weighing, productId);
    if (res.outcome == WeighOutcome.removed) _setRun(r.copyWith(weighing: res.state));
  }

  WeighResult pressWeigh() {
    final r = run;
    if (r?.session == null || !_isStep(MissionActivity.weigh)) {
      return const WeighResult(WeighingState(), WeighOutcome.nothing);
    }
    final res = s.scale.weigh(r!.weighing, r.session!.trolley);
    if (res.outcome == WeighOutcome.weighed) {
      _set(state.copyWith(progress: progress.addStat('weighed'), run: r.copyWith(weighing: res.state)));
      _happier();
    }
    return res;
  }

  void weighHelp() {
    final r = run;
    if (r?.session == null || !_isStep(MissionActivity.weigh)) return;
    _setRun(r!.copyWith(weighing: s.scale.weighAll(r.weighing, r.session!.trolley)));
  }

  bool finishWeighing() {
    final r = run;
    if (r?.session == null || !_isStep(MissionActivity.weigh)) return false;
    if (!s.scale.allWeighed(r!.weighing, r.session!.trolley)) return false;
    _advance();
    return true;
  }

  // ======================================================= CHECKOUT
  ScanOutcome scanUnit(String unitId) {
    final r = run;
    final c = r?.checkout;
    if (r == null || c == null || !_isStep(MissionActivity.scan)) return ScanOutcome.invalid;
    final res = s.checkout.scanUnit(c, unitId);
    if (res.outcome == ScanOutcome.scanned) {
      _set(state.copyWith(
          progress: progress.addStat('scans'),
          run: r.copyWith(checkout: res.checkout, satisfaction: s.customers.raiseSatisfaction(r.satisfaction, 2))));
    }
    return res.outcome;
  }

  String? nextUnscanned() {
    final c = run?.checkout;
    return c == null ? null : s.checkout.nextUnscanned(c);
  }

  List<CheckoutIssue> checkoutIssues() {
    final r = run;
    if (r?.checkout == null || r?.session == null) return const [CheckoutIssue.nothingToScan];
    return s.checkoutValidator.validateForPayment(r!.checkout!, r.session!.trolley);
  }

  bool finishScanning() {
    if (!_isStep(MissionActivity.scan) || checkoutIssues().isNotEmpty) return false;
    _advance();
    return true;
  }

  // ======================================================== PAYMENT
  void choosePaymentMethod(PaymentMethod m) {
    final r = run;
    final c = r?.checkout;
    if (r == null || c == null || !_isStep(MissionActivity.pay)) return;
    if (r.payment?.completed ?? false) return;
    _setRun(r.copyWith(paymentMethod: m, payment: s.payments.start(m, c.subtotal(s.catalog))));
  }

  PaymentOutcome _pay(PaymentResult Function(PaymentSimulation) f) {
    final r = run;
    final p = r?.payment;
    if (r == null || p == null || !_isStep(MissionActivity.pay)) return PaymentOutcome.notReady;
    final res = f(p);
    _setRun(r.copyWith(payment: res.payment));
    return res.outcome;
  }

  PaymentOutcome insertMoney(int value) => _pay((p) => s.payments.insert(p, value));
  PaymentOutcome tapCard() => _pay(s.payments.tapCard);
  PaymentOutcome giveChange(int value) => _pay((p) => s.payments.giveChange(p, value));
  void removeMoney() => _pay((p) => PaymentResult(s.payments.removeLast(p), PaymentOutcome.accepted));
  void takeBackChange() => _pay((p) => PaymentResult(s.payments.takeBackChange(p), PaymentOutcome.accepted));
  void paymentHelp() => _pay((p) => PaymentResult(s.payments.help(p), PaymentOutcome.accepted));

  /// Completes the payment exactly once, then moves on.
  PaymentOutcome completePayment() {
    final r = run;
    final p = r?.payment;
    if (r == null || p == null || !_isStep(MissionActivity.pay)) return PaymentOutcome.notReady;
    final issues = checkoutIssues();
    if (issues.isNotEmpty) return PaymentOutcome.notReady;
    final res = s.payments.complete(p);
    if (res.outcome != PaymentOutcome.completed) return res.outcome;
    _set(state.copyWith(
      progress: progress.addStat('payments'),
      run: r.copyWith(payment: res.payment, checkout: r.checkout!.copyWith(paymentState: PaymentState.paid)),
    ));
    _happier(10);
    _advance();
    return PaymentOutcome.completed;
  }

  // ======================================================== BAGGING
  BagOutcome placeInBag(String unitId, String bagId) {
    final r = run;
    final b = r?.bagging;
    if (r == null || b == null || !_isStep(MissionActivity.bag)) return BagOutcome.notFound;
    final res = s.bagging.place(b, unitId, bagId, explorer: _explorer);
    if (res.outcome == BagOutcome.placed) _setRun(r.copyWith(bagging: res.state));
    return res.outcome;
  }

  void unbag(String unitId) {
    final r = run;
    final b = r?.bagging;
    if (r == null || b == null || !_isStep(MissionActivity.bag)) return;
    final res = s.bagging.unbag(b, unitId);
    if (res.outcome == BagOutcome.removed) _setRun(r.copyWith(bagging: res.state));
  }

  void bagHelp() {
    final r = run;
    final b = r?.bagging;
    if (r == null || b == null || !_isStep(MissionActivity.bag)) return;
    _setRun(r.copyWith(bagging: s.bagging.autoPack(b)));
  }

  /// Hands the bags over. Requires payment and every unit packed.
  bool handOverBags() {
    final r = run;
    final b = r?.bagging;
    if (r == null || b == null || !_isStep(MissionActivity.bag)) return false;
    final paid = r.payment?.completed ?? r.checkout?.paymentState == PaymentState.paid;
    if (s.checkoutValidator.validateForCompletion(paid: paid, allBagged: b.allBagged).isNotEmpty) return false;
    final res = s.bagging.handOver(b);
    if (res.outcome != BagOutcome.handedOver) return false;
    _set(state.copyWith(
      progress: progress.addStat('orders_bagged'),
      run: r.copyWith(bagging: res.state, session: r.session?.copyWith(status: SessionStatus.finished)),
    ));
    _happier(15);
    _advance();
    return true;
  }

  // ======================================================== DELIVERY
  void openTruckDoor() => _set(state.copyWith(warehouse: s.warehouse.openTruckDoor(state.warehouse)));

  bool unloadBox(String boxId) {
    final res = s.warehouse.unloadBox(state.warehouse, boxId);
    if (res.ok) _set(state.copyWith(warehouse: res.warehouse));
    return res.ok;
  }

  Map<String, int> openBox(String boxId) {
    final res = s.warehouse.openBox(state.warehouse, boxId);
    if (!res.ok) return const {};
    final r = run;
    var next = state.copyWith(warehouse: res.warehouse);
    if (r != null && _isStep(MissionActivity.delivery)) {
      next = next.copyWith(run: r.copyWith(task: r.task.advance(boxId)));
    }
    _set(next);
    return res.opened;
  }

  /// Free-play: order a truck for everything low on unlocked shelves.
  int orderDelivery() {
    final need = <String, int>{};
    for (final shelf in state.shelves.values) {
      if (!progress.unlockedDepartments.contains(shelf.departmentId)) continue;
      need.addAll(s.shelfInventory.deficit(shelf));
    }
    // Only ask for what the backroom cannot already cover.
    need.removeWhere((k, v) => (state.warehouse.stock[k] ?? 0) >= v);
    if (need.isEmpty) need.addAll({for (final p in s.catalog.products.take(3)) p.productId: 6});
    final wh = s.warehouse.scheduleDelivery(state.warehouse, need, s.catalog,
        boxSize: s.progression.boxSize(progress.storeUpgrades));
    _set(state.copyWith(warehouse: wh));
    return wh.boxes.where((b) => b.state == BoxState.inTruck).length;
  }

  /// Free-play: clear opened boxes once everything is unpacked.
  bool tidyWarehouse() {
    if (!s.warehouse.allOpened(state.warehouse)) return false;
    _set(state.copyWith(warehouse: s.warehouse.tidy(state.warehouse)));
    return true;
  }

  bool finishDelivery() {
    if (!_isStep(MissionActivity.delivery) || !s.warehouse.allOpened(state.warehouse)) return false;
    _set(state.copyWith(warehouse: s.warehouse.tidy(state.warehouse)));
    _advance();
    return true;
  }

  // ========================================================= RESTOCK
  ShelfOutcome restockSlot(String shelfId, int slotIndex, String productId) {
    final p = s.catalog.byId(productId);
    if (p == null) return ShelfOutcome.unknownShelf;
    final res = s.shelfRestock.restock(state.shelves, state.warehouse, shelfId, slotIndex, p);
    if (!res.ok) return res.outcome;
    final r = run;
    var next = state.copyWith(shelves: res.shelves, warehouse: res.warehouse, progress: progress.addStat('restocked'));
    if (r != null && _isStep(MissionActivity.restock)) {
      next = next.copyWith(
          run: r.copyWith(task: TaskState(target: r.task.target, progress: r.task.progress + 1, done: r.task.done)));
    }
    _set(next);
    return ShelfOutcome.ok;
  }

  String? get restockShelfId {
    final id = run?.missionId;
    return id == null ? null : s.missions.byId(id)?.restockShelfId;
  }

  bool restockTargetFull() {
    final shelf = state.shelves[restockShelfId];
    return shelf != null && !shelf.needsRestock;
  }

  /// "Help me" for restocking: fills the rest of the target shelf.
  void restockHelp() {
    final shelf = state.shelves[restockShelfId];
    if (shelf == null) return;
    for (var i = 0; i < shelf.shelfSlots.length; i++) {
      while (true) {
        final cur = state.shelves[shelf.shelfId]!.shelfSlots[i];
        if (cur.quantity >= shelf.shelfCapacity) break;
        if (restockSlot(shelf.shelfId, i, cur.productId) != ShelfOutcome.ok) {
          quickRestockSlot(shelf.shelfId, i);
          break;
        }
      }
    }
  }

  bool finishRestock() {
    if (!_isStep(MissionActivity.restock) || !restockTargetFull()) return false;
    _advance();
    return true;
  }

  // ===================================================== MINI-GAMES
  SortOutcome sortItem(String productId, String departmentId) {
    final r = run;
    final p = s.catalog.byId(productId);
    if (r == null || p == null) return SortOutcome.wrong;
    if (r.task.done.contains(productId)) return SortOutcome.alreadySorted;
    if (s.departments.forProduct(p).departmentId != departmentId) return SortOutcome.wrong;
    if (_isStep(MissionActivity.sort)) _setRun(r.copyWith(task: r.task.advance(productId)));
    return SortOutcome.correct;
  }

  /// Generic progress for clean / claw / popcorn / samples / flowers / gift wrap.
  void taskProgress(String id) {
    final r = run;
    if (r == null) return;
    final a = r.step?.activity;
    if (a == null || a.isPipeline && a != MissionActivity.giftWrap) return;
    _setRun(r.copyWith(task: r.task.advance(id)));
  }

  void chooseDecoration(String id) {
    final r = run;
    if (r == null || !_isStep(MissionActivity.decorate)) return;
    _set(state.copyWith(
        progress: s.progression.grantDecoration(progress, id), run: r.copyWith(task: r.task.advance(id))));
  }

  bool finishTask() {
    final r = run;
    if (r == null || r.step == null) return false;
    if (!r.task.complete) return false;
    _advance();
    return true;
  }

  // ================================================== STORE & SETTINGS
  PurchaseOutcome buyItem(String id) {
    final (p, outcome) = s.progression.buy(progress, id);
    if (outcome != PurchaseOutcome.bought) return outcome;
    var next = state.copyWith(progress: p);
    if (s.progression.item(id)?.kind != null) {
      next = next.copyWith(
          shelves: s.shelfInventory.withCapacity(next.shelves, (sh) => s.progression.capacityFor(sh, p.storeUpgrades)));
    }
    _set(next);
    return outcome;
  }

  void toggleDecoration(String id, bool on) =>
      _set(state.copyWith(progress: s.progression.applyDecoration(progress, id, on)));

  void setAgeMode(AgeMode m) => _set(state.copyWith(progress: progress.copyWith(ageMode: m)));

  void updateSettings(GameSettings settings) => _set(state.copyWith(progress: progress.copyWith(settings: settings)));

  void markTutorialSeen(String id) {
    if (progress.tutorialsSeen.contains(id)) return;
    _set(state.copyWith(progress: progress.copyWith(tutorialsSeen: {...progress.tutorialsSeen, id})));
  }

  /// Parent-only: start over.
  Future<void> resetGame() async {
    await _save.wipe();
    state = _save.freshState();
  }

  Future<void> flushSave() => _save.saveNow(state);

  // ================================================== QUERIES
  ProductDefinition product(String id) => s.catalog[id];
}
