import '../../products/domain/entities/product_definition.dart';
import '../../departments/domain/department_manager.dart';
import '../../products/domain/services/product_catalog_service.dart';
import '../../shelves/domain/entities/shelf.dart';
import '../../trolley/domain/trolley.dart';
import 'mission.dart';

/// Levels, unlock order and step planning.
class MissionManager {
  MissionManager(List<SupermarketMission> missions)
      : missions = List.unmodifiable(missions),
        _byId = {for (final m in missions) m.missionId: m};

  final List<SupermarketMission> missions;
  final Map<String, SupermarketMission> _byId;

  SupermarketMission? byId(String id) => _byId[id];
  SupermarketMission byNumber(int n) => missions[n - 1];

  bool isUnlocked(SupermarketMission m, Set<int> completed) =>
      m.number == 1 || completed.contains(m.number - 1);

  /// The first mission not yet completed (or the last one).
  SupermarketMission nextMission(Set<int> completed) => missions.firstWhere(
      (m) => !completed.contains(m.number),
      orElse: () => missions.last);

  /// Flattens activities: tasks before the first pipeline step run once,
  /// the pipeline repeats per customer, trailing tasks run once.
  List<RunStep> planSteps(List<MissionActivity> activities, int orderCount) {
    final first = activities.indexWhere((a) => a.isPipeline);
    if (first < 0) return [for (final a in activities) RunStep(a)];
    final last = activities.lastIndexWhere((a) => a.isPipeline);
    final pre = activities.sublist(0, first);
    final mid = activities.sublist(first, last + 1);
    final post = activities.sublist(last + 1);
    final repeats = orderCount < 1 ? 1 : orderCount;
    return [
      for (final a in pre) RunStep(a),
      for (var o = 0; o < repeats; o++)
        for (final a in mid) RunStep(a, o),
      for (final a in post) RunStep(a, repeats - 1),
    ];
  }

  Map<int, List<String>> chapters() {
    final out = <int, List<String>>{};
    for (final m in missions) {
      out.putIfAbsent(m.chapter, () => []).add(m.missionId);
    }
    return out;
  }

  static const chapterTitles = {
    1: 'First Shopping Trip',
    2: 'Fruits & Bakery',
    3: 'Grocery Explorer',
    4: 'Shelf Master',
    5: 'Checkout Champion',
    6: 'Supermarket Manager',
    7: 'Super Store Challenge',
  };
}

/// Static checks run on every mission before it can be offered.
class MissionValidator {
  const MissionValidator(this.catalog, this.departments, this.shelves);
  final ProductCatalogService catalog;
  final DepartmentManager departments;
  final Map<String, Shelf> shelves;

  List<String> validate(SupermarketMission m) {
    final issues = <String>[];
    final id = m.missionId;
    bool open(String deptId) => departments.isOpenForMission(deptId, m.number);

    if (m.title.trim().isEmpty) issues.add('$id has no title');
    final acts = m.requiredActivities;
    if (acts.isEmpty) issues.add('$id has no activities');
    if (m.hasShopping && m.orders.isEmpty) issues.add('$id shops with no orders');
    for (final o in m.orders) {
      if (o.items.isEmpty) issues.add('$id has an empty order');
      for (final e in o.items.entries) {
        final p = catalog.byId(e.key);
        if (p == null) {
          issues.add('$id unknown product ${e.key}');
          continue;
        }
        if (e.value < 1 || e.value > 6) issues.add('$id bad quantity for ${e.key}');
        final dept = departments.forProduct(p).departmentId;
        if (!open(dept)) issues.add('$id needs locked department $dept (${e.key})');
      }
      if (o.units > defaultTrolleyCapacity) issues.add('$id order exceeds trolley');
    }
    for (final pid in m.taskProducts) {
      final p = catalog.byId(pid);
      if (p == null) {
        issues.add('$id unknown task product $pid');
      } else if (!open(departments.forProduct(p).departmentId)) {
        issues.add('$id task product $pid is locked');
      }
    }
    if (acts.contains(MissionActivity.restock) || acts.contains(MissionActivity.delivery)) {
      final shelf = shelves[m.restockShelfId];
      if (shelf == null) {
        issues.add('$id restock without a valid shelf');
      } else if (!open(shelf.departmentId)) {
        issues.add('$id restocks a locked department');
      }
    }
    // Legal order: weigh after shop, scan after weigh, pay after scan, bag after pay.
    int idx(MissionActivity a) => acts.indexOf(a);
    void after(MissionActivity a, MissionActivity b) {
      if (acts.contains(a) && (idx(b) < 0 || idx(a) < idx(b))) {
        issues.add('$id: ${a.name} must come after ${b.name}');
      }
    }

    after(MissionActivity.weigh, MissionActivity.shop);
    after(MissionActivity.scan, MissionActivity.shop);
    after(MissionActivity.pay, MissionActivity.scan);
    after(MissionActivity.bag, MissionActivity.pay);
    if (acts.contains(MissionActivity.delivery) && !acts.contains(MissionActivity.restock)) {
      issues.add('$id delivery must be followed by restocking');
    }
    for (final a in [MissionActivity.sort]) {
      if (acts.contains(a) && m.taskProducts.length < 3) issues.add('$id sort needs ≥3 products');
    }
    if (acts.contains(MissionActivity.samples)) {
      if (m.taskProducts.isEmpty) issues.add('$id samples need bakery products');
      for (final pid in m.taskProducts) {
        if (catalog.byId(pid)?.category != ProductCategory.bakery) issues.add('$id sample $pid is not bakery');
      }
    }
    for (final a in [MissionActivity.clean, MissionActivity.claw, MissionActivity.popcorn,
      MissionActivity.samples, MissionActivity.flowers]) {
      if (acts.contains(a) && m.taskCount < 1) issues.add('$id ${a.name} needs a count');
    }
    return issues;
  }

  List<String> validateAll(List<SupermarketMission> missions) {
    final issues = <String>[];
    if (missions.length < 100) issues.add('Only ${missions.length} missions');
    final ids = <String>{};
    for (var i = 0; i < missions.length; i++) {
      if (missions[i].number != i + 1) issues.add('Mission numbering gap at ${i + 1}');
      if (!ids.add(missions[i].missionId)) issues.add('Duplicate ${missions[i].missionId}');
      issues.addAll(validate(missions[i]));
    }
    return issues;
  }
}
