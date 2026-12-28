import '../../products/domain/entities/product_definition.dart';
import 'department.dart';

/// Departments and their unlock rules.
class DepartmentManager {
  DepartmentManager(List<Department> departments)
      : departments = List.unmodifiable(departments),
        _byId = {for (final d in departments) d.departmentId: d};

  final List<Department> departments;
  final Map<String, Department> _byId;

  Department? byId(String id) => _byId[id];
  Department operator [](String id) => _byId[id]!;

  Department forCategory(ProductCategory c) =>
      departments.firstWhere((d) => d.productCategories.contains(c));

  Department forProduct(ProductDefinition p) => forCategory(p.category);

  /// A department is open once the player has completed its unlock mission.
  bool isUnlocked(String departmentId, int highestCompletedMission) {
    final d = _byId[departmentId];
    if (d == null) return false;
    return highestCompletedMission >= d.unlockAfterMission;
  }

  /// Departments open *during* mission [number] (its predecessor is done).
  bool isOpenForMission(String departmentId, int number) =>
      isUnlocked(departmentId, number - 1);

  List<Department> unlocked(int highestCompletedMission) => departments
      .where((d) => highestCompletedMission >= d.unlockAfterMission)
      .toList();

  /// Departments that open exactly when [missionNumber] is completed.
  List<Department> unlockedBy(int missionNumber) =>
      departments.where((d) => d.unlockAfterMission == missionNumber).toList();
}
