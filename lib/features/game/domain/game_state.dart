import '../../../core/utilities/json.dart';
import '../../bagging/domain/bagging.dart';
import '../../checkout/domain/checkout.dart';
import '../../missions/domain/mission.dart';
import '../../payment/domain/payment.dart';
import '../../products/domain/services/product_catalog_service.dart';
import '../../progression/domain/store_progress.dart';
import '../../shelves/domain/entities/shelf.dart';
import '../../shopping/domain/entities/shopping_session.dart';
import '../../warehouse/domain/warehouse.dart';
import '../../weighing/domain/weighing.dart';

/// Progress of a non-shopping activity (delivery, restock, sort, clean, …).
class TaskState {
  const TaskState({this.target = 0, this.progress = 0, this.done = const {}});
  final int target;
  final int progress;

  /// Ids finished so far (sorted products, cleaned messes, wrapped gifts…).
  final Set<String> done;

  bool get complete => target > 0 && progress >= target;

  TaskState advance(String id) =>
      done.contains(id) ? this : TaskState(target: target, progress: progress + 1, done: {...done, id});

  Map<String, Object?> toJson() => {'t': target, 'p': progress, 'd': done.toList()};
  static TaskState fromJson(Map<String, Object?> j) => TaskState(
        target: (j['t'] as num?)?.toInt() ?? 0,
        progress: (j['p'] as num?)?.toInt() ?? 0,
        done: stringSet(j['d']),
      );
}

/// What the reward screen shows (persisted so it survives a restart).
class RunResult {
  const RunResult({
    required this.coins,
    required this.stars,
    this.sticker,
    this.badges = const [],
    this.departments = const [],
    this.firstTime = false,
  });
  final int coins, stars;
  final String? sticker;
  final List<String> badges;
  final List<String> departments;
  final bool firstTime;

  Map<String, Object?> toJson() =>
      {'c': coins, 's': stars, 'st': sticker, 'b': badges, 'd': departments, 'f': firstTime};
  static RunResult fromJson(Map<String, Object?> j) => RunResult(
        coins: (j['c'] as num?)?.toInt() ?? 0,
        stars: (j['s'] as num?)?.toInt() ?? 0,
        sticker: j['st'] as String?,
        badges: stringList(j['b']),
        departments: stringList(j['d']),
        firstTime: j['f'] == true,
      );
}

/// The active mission (or Free Shopping) session: restored exactly on launch.
class MissionRun {
  const MissionRun({
    required this.runId,
    required this.missionId,
    required this.orders,
    required this.steps,
    this.stepIndex = 0,
    this.session,
    this.weighing = const WeighingState(),
    this.checkout,
    this.payment,
    this.bagging,
    this.task = const TaskState(),
    this.paymentMethod,
    this.satisfaction = 40,
    this.rewardGranted = false,
    this.result,
  });

  final String runId;

  /// Null for Free Shopping.
  final String? missionId;
  final List<CustomerOrder> orders;
  final List<RunStep> steps;
  final int stepIndex;
  final ShoppingSession? session;
  final WeighingState weighing;
  final CheckoutSession? checkout;
  final PaymentSimulation? payment;
  final BaggingState? bagging;
  final TaskState task;

  /// Null = let the child choose (Free Shopping).
  final PaymentMethod? paymentMethod;
  final int satisfaction;
  final bool rewardGranted;
  final RunResult? result;

  bool get isFreePlay => missionId == null;
  bool get finished => stepIndex >= steps.length;
  RunStep? get step => finished ? null : steps[stepIndex];
  int get orderIndex => step?.orderIndex ?? (orders.isEmpty ? 0 : orders.length - 1);
  CustomerOrder? get order => orders.isEmpty ? null : orders[orderIndex.clamp(0, orders.length - 1)];

  MissionRun copyWith({
    int? stepIndex,
    ShoppingSession? session,
    WeighingState? weighing,
    CheckoutSession? checkout,
    PaymentSimulation? payment,
    BaggingState? bagging,
    TaskState? task,
    PaymentMethod? paymentMethod,
    int? satisfaction,
    bool? rewardGranted,
    RunResult? result,
    bool clearCheckout = false,
  }) =>
      MissionRun(
        runId: runId,
        missionId: missionId,
        orders: orders,
        steps: steps,
        stepIndex: stepIndex ?? this.stepIndex,
        session: session ?? this.session,
        weighing: weighing ?? this.weighing,
        checkout: clearCheckout ? null : (checkout ?? this.checkout),
        payment: clearCheckout ? null : (payment ?? this.payment),
        bagging: clearCheckout ? null : (bagging ?? this.bagging),
        task: task ?? this.task,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        satisfaction: satisfaction ?? this.satisfaction,
        rewardGranted: rewardGranted ?? this.rewardGranted,
        result: result ?? this.result,
      );

  Map<String, Object?> toJson() => {
        'id': runId,
        'mission': missionId,
        'orders': [
          for (final o in orders) {'c': o.customerId, 'i': o.items},
        ],
        'steps': [for (final s in steps) s.toJson()],
        'step': stepIndex,
        'session': session?.toJson(),
        'weighing': weighing.toJson(),
        'checkout': checkout?.toJson(),
        'payment': payment?.toJson(),
        'bagging': bagging?.toJson(),
        'task': task.toJson(),
        'method': paymentMethod?.name,
        'sat': satisfaction,
        'rewarded': rewardGranted,
        'result': result?.toJson(),
      };

  static Map<String, Object?> _m(Object? o) => (o as Map).cast<String, Object?>();

  static MissionRun fromJson(Map<String, Object?> j) => MissionRun(
        runId: j['id'].toString(),
        missionId: j['mission'] as String?,
        orders: [
          for (final o in (j['orders'] as List? ?? const []))
            CustomerOrder(_m(o)['c'].toString(), intMap(_m(o)['i'])),
        ],
        steps: [for (final s in (j['steps'] as List? ?? const [])) RunStep.fromJson(_m(s))],
        stepIndex: (j['step'] as num?)?.toInt() ?? 0,
        session: j['session'] is Map ? ShoppingSession.fromJson(_m(j['session'])) : null,
        weighing: j['weighing'] is Map ? WeighingState.fromJson(_m(j['weighing'])) : const WeighingState(),
        checkout: j['checkout'] is Map ? CheckoutSession.fromJson(_m(j['checkout'])) : null,
        payment: j['payment'] is Map ? PaymentSimulation.fromJson(_m(j['payment'])) : null,
        bagging: j['bagging'] is Map ? BaggingState.fromJson(_m(j['bagging'])) : null,
        task: j['task'] is Map ? TaskState.fromJson(_m(j['task'])) : const TaskState(),
        paymentMethod: j['method'] == null ? null : enumByName(PaymentMethod.values, j['method'], PaymentMethod.auto),
        satisfaction: (j['sat'] as num?)?.toInt() ?? 40,
        rewardGranted: j['rewarded'] == true,
        result: j['result'] is Map ? RunResult.fromJson(_m(j['result'])) : null,
      );

  /// True when every product id referenced exists in [catalog].
  bool isConsistentWith(ProductCatalogService catalog) {
    bool ok(String id) => catalog.exists(id.split('#').first);
    return orders.every((o) => o.items.keys.every(ok)) &&
        (session?.trolley.collectedProducts.keys.every(ok) ?? true) &&
        (checkout?.units.every((u) => ok(u.productId)) ?? true);
  }
}

class GameState {
  const GameState({
    required this.progress,
    required this.shelves,
    required this.warehouse,
    this.run,
  });

  final StoreProgress progress;
  final Map<String, Shelf> shelves;
  final WarehouseState warehouse;
  final MissionRun? run;

  GameState copyWith({
    StoreProgress? progress,
    Map<String, Shelf>? shelves,
    WarehouseState? warehouse,
    MissionRun? run,
    bool clearRun = false,
  }) =>
      GameState(
        progress: progress ?? this.progress,
        shelves: shelves ?? this.shelves,
        warehouse: warehouse ?? this.warehouse,
        run: clearRun ? null : (run ?? this.run),
      );
}
