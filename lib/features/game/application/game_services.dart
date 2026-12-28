import '../../bagging/domain/bagging.dart';
import '../../checkout/domain/checkout.dart';
import '../../customers/data/customers_data.dart';
import '../../customers/domain/customer_manager.dart';
import '../../departments/domain/department_manager.dart';
import '../../missions/data/missions_data.dart';
import '../../missions/domain/mission.dart';
import '../../missions/domain/mission_manager.dart';
import '../../payment/domain/payment.dart';
import '../../products/domain/services/product_catalog_service.dart';
import '../../progression/domain/progression_services.dart';
import '../../shelves/data/shelf_layout_data.dart';
import '../../shelves/domain/services/shelf_inventory_service.dart';
import '../../shopping/domain/services/shopping_services.dart';
import '../../warehouse/domain/warehouse.dart';
import '../../weighing/domain/weighing.dart';

/// Every domain service, wired once. Pure Dart: safe to use in tests.
class GameServices {
  GameServices._(this.layout, List<SupermarketMission> missionList)
      : catalog = ProductCatalogService(layout.products),
        departments = DepartmentManager(layout.departments),
        customers = CustomerManager(customersData),
        missions = MissionManager(missionList) {
    scanner = BarcodeScannerService(catalog);
    checkout = CheckoutService(catalog, scanner);
    checkoutValidator = CheckoutValidator(catalog);
    scale = ProduceScaleService(catalog);
    bagging = BaggingService(catalog);
    progression = StoreProgressionManager(departments);
    rewards = RewardManager(progression);
    missionValidator = MissionValidator(catalog, departments, layout.shelves);
  }

  factory GameServices.standard() => GameServices._(StoreLayout.generate(), missionsData);

  final StoreLayout layout;
  final ProductCatalogService catalog;
  final DepartmentManager departments;
  final CustomerManager customers;
  final MissionManager missions;
  final shelfInventory = const ShelfInventoryService();
  final shelfRestock = const ShelfRestockService();
  final warehouse = const WarehouseManager();
  final lists = const ShoppingListManager();
  final shopping = const ShoppingSessionManager();
  final payments = const PaymentSimulationService();
  late final BarcodeScannerService scanner;
  late final CheckoutService checkout;
  late final CheckoutValidator checkoutValidator;
  late final ProduceScaleService scale;
  late final BaggingService bagging;
  late final StoreProgressionManager progression;
  late final RewardManager rewards;
  late final MissionValidator missionValidator;
}
