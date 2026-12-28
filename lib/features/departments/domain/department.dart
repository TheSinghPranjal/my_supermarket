import 'package:flutter/painting.dart' show Color;

import '../../products/domain/entities/product_definition.dart';

enum DepartmentFixture { shelf, crates, fridge, freezer }

class Department {
  const Department({
    required this.departmentId,
    required this.name,
    required this.iconProductId,
    required this.tint,
    required this.fixture,
    required this.productCategories,
    required this.unlockAfterMission,
    this.shelfIds = const [],
  });

  final String departmentId;
  final String name;
  final String iconProductId;
  final Color tint;
  final DepartmentFixture fixture;
  final List<ProductCategory> productCategories;

  /// The department opens once this mission number has been completed
  /// (0 = open from the start).
  final int unlockAfterMission;
  final List<String> shelfIds;

  String get iconPath => 'icons/departments/$departmentId';
  String get backgroundAsset => 'scenes/aisle/$departmentId';

  Department withShelves(List<String> ids) => Department(
        departmentId: departmentId,
        name: name,
        iconProductId: iconProductId,
        tint: tint,
        fixture: fixture,
        productCategories: productCategories,
        unlockAfterMission: unlockAfterMission,
        shelfIds: ids,
      );
}
