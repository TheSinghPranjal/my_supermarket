import '../../payment/domain/payment.dart';

enum MissionActivity {
  shop,
  weigh,
  scan,
  pay,
  giftWrap,
  bag,
  delivery,
  restock,
  sort,
  clean,
  claw,
  popcorn,
  decorate,
  samples,
  flowers,
}

/// Activities that repeat for each customer in a queue.
const pipelineActivities = {
  MissionActivity.shop,
  MissionActivity.weigh,
  MissionActivity.scan,
  MissionActivity.pay,
  MissionActivity.giftWrap,
  MissionActivity.bag,
};

extension MissionActivityX on MissionActivity {
  bool get isPipeline => pipelineActivities.contains(this);

  String get label => switch (this) {
        MissionActivity.shop => 'Shop',
        MissionActivity.weigh => 'Weigh',
        MissionActivity.scan => 'Scan',
        MissionActivity.pay => 'Pay',
        MissionActivity.giftWrap => 'Gift wrap',
        MissionActivity.bag => 'Pack bags',
        MissionActivity.delivery => 'Delivery',
        MissionActivity.restock => 'Restock',
        MissionActivity.sort => 'Sort',
        MissionActivity.clean => 'Clean',
        MissionActivity.claw => 'Toy catcher',
        MissionActivity.popcorn => 'Popcorn',
        MissionActivity.decorate => 'Decorate',
        MissionActivity.samples => 'Samples',
        MissionActivity.flowers => 'Flowers',
      };
}

class CustomerOrder {
  const CustomerOrder(this.customerId, this.items);
  final String customerId;

  /// Product id → quantity, in list order.
  final Map<String, int> items;

  int get units => items.values.fold(0, (a, b) => a + b);
}

class SupermarketMission {
  const SupermarketMission({
    required this.number,
    required this.chapter,
    required this.title,
    required this.story,
    required this.customerId,
    required this.orders,
    required this.requiredActivities,
    this.paymentMethod = PaymentMethod.auto,
    this.restockShelfId,
    this.taskProducts = const [],
    this.taskCount = 0,
  });

  final int number;
  final int chapter;
  final String title;
  final String story;

  /// The customer who presents the mission (first in the queue).
  final String customerId;
  final List<CustomerOrder> orders;
  final List<MissionActivity> requiredActivities;
  final PaymentMethod paymentMethod;
  final String? restockShelfId;
  final List<String> taskProducts;
  final int taskCount;

  String get missionId => 'm${number.toString().padLeft(3, '0')}';

  /// Mission N unlocks when mission N-1 is completed.
  int get unlockAfterMission => number - 1;

  bool get hasShopping => requiredActivities.contains(MissionActivity.shop);

  int get totalUnits => orders.fold(0, (a, o) => a + o.units);

  int get difficulty {
    final lines = orders.fold(0, (a, o) => a + o.items.length);
    final score = lines + requiredActivities.length + orders.length * 2;
    return (score / 4).ceil().clamp(1, 5);
  }

  int get rewardCoins => 4 + 2 * totalUnits.clamp(0, 20) + 5 * (orders.length - 1).clamp(0, 5) +
      (hasShopping ? 0 : 6 + taskCount);
  int get rewardStars => 3;
}

/// One concrete step in a run (activity + which customer it is for).
class RunStep {
  const RunStep(this.activity, [this.orderIndex = 0]);
  final MissionActivity activity;
  final int orderIndex;

  Map<String, Object?> toJson() => {'a': activity.name, 'o': orderIndex};
  static RunStep fromJson(Map<String, Object?> j) => RunStep(
        MissionActivity.values.firstWhere((a) => a.name == j['a'], orElse: () => MissionActivity.shop),
        (j['o'] as num?)?.toInt() ?? 0,
      );

  @override
  bool operator ==(Object other) =>
      other is RunStep && other.activity == activity && other.orderIndex == orderIndex;
  @override
  int get hashCode => Object.hash(activity, orderIndex);
}
