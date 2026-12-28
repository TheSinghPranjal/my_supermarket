import '../../../core/sketch/palette.dart';
import '../../products/domain/entities/product_definition.dart';
import '../domain/department.dart';

typedef _C = ProductCategory;

/// Department order is also the left→right order in the store.
const rawDepartments = <Department>[
  Department(departmentId: 'produce', name: 'Fruit & Veg', iconProductId: 'apple',
      tint: Palette.green, fixture: DepartmentFixture.crates,
      productCategories: [_C.fruit, _C.vegetable], unlockAfterMission: 0),
  Department(departmentId: 'bakery', name: 'Bakery', iconProductId: 'croissant',
      tint: Palette.cheese, fixture: DepartmentFixture.shelf,
      productCategories: [_C.bakery], unlockAfterMission: 0),
  Department(departmentId: 'dairy', name: 'Dairy', iconProductId: 'milk',
      tint: Palette.sky, fixture: DepartmentFixture.fridge,
      productCategories: [_C.dairy], unlockAfterMission: 0),
  Department(departmentId: 'drinks', name: 'Drinks', iconProductId: 'orange_juice',
      tint: Palette.orange, fixture: DepartmentFixture.shelf,
      productCategories: [_C.beverage], unlockAfterMission: 20),
  Department(departmentId: 'pantry', name: 'Pantry', iconProductId: 'honey',
      tint: Palette.peach, fixture: DepartmentFixture.shelf,
      productCategories: [_C.pantry], unlockAfterMission: 22),
  Department(departmentId: 'snacks', name: 'Snacks & Sweets', iconProductId: 'chocolate',
      tint: Palette.pink, fixture: DepartmentFixture.shelf,
      productCategories: [_C.snack], unlockAfterMission: 25),
  Department(departmentId: 'frozen', name: 'Frozen', iconProductId: 'ice_cream',
      tint: Palette.blue, fixture: DepartmentFixture.freezer,
      productCategories: [_C.frozen], unlockAfterMission: 32),
  Department(departmentId: 'household', name: 'Household', iconProductId: 'soap',
      tint: Palette.purple, fixture: DepartmentFixture.shelf,
      productCategories: [_C.household], unlockAfterMission: 60),
  Department(departmentId: 'toys', name: 'Toys & School', iconProductId: 'teddy',
      tint: Palette.lilac, fixture: DepartmentFixture.shelf,
      productCategories: [_C.toy, _C.stationery, _C.party], unlockAfterMission: 70),
];
