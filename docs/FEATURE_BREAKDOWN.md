# Feature Breakdown

| # | Feature | Screens / widgets | Services | Tests |
|---|---|---|---|---|
| 1 | Product catalogue | ProductArt | ProductCatalogService | domain/catalog_and_shelves_test |
| 2 | Departments & map | StoreMapScreen | DepartmentManager, StoreProgressionManager | domain/progression_save_test |
| 3 | Shelves | AisleScene, DepartmentView | ShelfInventoryService | domain/catalog_and_shelves_test |
| 4 | Shopping list | ShoppingListPanel | ShoppingListManager | domain/shopping_test |
| 5 | Trolley | ShoppingTrolleyWidget | TrolleyManager, ShoppingSessionManager | domain/shopping_test |
| 6 | Warehouse & delivery | DeliveryScene, DeliveryView, WarehouseScreen | WarehouseManager | missions_test, widget/screens_test |
| 7 | Restocking | RestockScene, RestockView | ShelfRestockService | domain/catalog_and_shelves_test |
| 8 | Weighing | WeighingScene | ProduceScaleService | domain/shopping_test |
| 9 | Scanner & checkout | CheckoutScene | BarcodeScannerService, CheckoutService, CheckoutValidator | domain/checkout_payment_bagging_test |
| 10 | Payment | PaymentScene | PaymentSimulationService | domain/checkout_payment_bagging_test |
| 11 | Bagging | BaggingScene | BaggingService | domain/checkout_payment_bagging_test |
| 12 | Customers | CustomerAvatar (10 characters, 10 poses) | CustomerManager | missions_test |
| 13 | Missions | MissionSelectScreen, MissionBriefing, RunScreen, RewardScene | MissionManager, MissionValidator | missions_test |
| 14 | Rewards & album | AlbumScreen, StickerView | RewardManager | domain/progression_save_test |
| 15 | Store upgrades & decorations | StoreManagerScreen | StoreProgressionManager | domain/progression_save_test |
| 16 | Mini-games | SortGame, CleanGame, ClawGame, PopcornGame, GiftWrapGame, SamplesGame, FlowerStallGame, DecorateGame | controller task intents, FlowerStallService | widget/screens_test, domain/flower_stall_test |
| 17 | Free Shopping | FreePlayScreen, FreeMiniGameScreen + same checkout pipeline | ShoppingSessionManager | domain/progression_save_test |
| 18 | Persistence | – | SaveGameManager | domain/progression_save_test |
| 19 | Settings + parent gate | SettingsScreen, showParentGate | – | widget/screens_test |
| 20 | Audio / haptics | – | AudioManager | – |
