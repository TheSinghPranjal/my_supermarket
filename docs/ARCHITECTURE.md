# Architecture

## Layers
```
presentation (widgets, painters)  ──watch/select──▶  Riverpod providers
        │ intents (method calls)                         │
        ▼                                                ▼
SupermarketGameController (Notifier<GameState>) ──▶ pure domain services
        │                                                │
        ▼                                                ▼
SaveGameManager (Hive JSON)                       immutable entities
```
* **Domain services are pure Dart.** They take immutable state, return new state plus an
  outcome object. They do not import Flutter, so they are unit-tested in isolation.
* **One controller** (`SupermarketGameController`) owns `GameState` and is the only writer.
  Every successful action calls `SaveGameManager.scheduleSave()` (debounced 250 ms, flushed on
  app pause).
* **Widgets never mutate data.** They call controller intents (`pickFromShelf`, `scanUnit`,
  `insertMoney`, `placeInBag` and so on) and rebuild from `select`ed slices.

## GameState
```
GameState
 ├─ progress: StoreProgress   (coins, stars, completed missions, stickers, badges,
 │                             unlocked departments, upgrades, decorations, settings, age mode)
 ├─ shelves: Map<shelfId, Shelf>         (shelf stock)
 ├─ warehouse: WarehouseState            (backroom stock + pending delivery boxes)
 └─ run: MissionRun?                     (the active mission or free-play session)
       ├─ orders[] / orderIndex          (customers in the queue)
       ├─ stepIndex                      (current activity)
       ├─ session: ShoppingSession       (list + trolley)
       ├─ weighing: WeighingState
       ├─ checkout: CheckoutSession
       ├─ payment: PaymentSimulation
       ├─ bagging: BaggingState
       └─ task: TaskState                (delivery / restock / mini-game progress)
```

## Services (feature/domain)
| Service | Responsibility |
|---|---|
| ProductCatalogService | product definitions, lookup by id/barcode/category, validation |
| DepartmentManager | departments, shelf ids, unlock rules |
| ShelfInventoryService | take/place/restock with capacity & category rules, never negative |
| ShelfRestockService | moves warehouse stock into shelf slots |
| WarehouseManager | deliveries, boxes, opening, backroom counts |
| ShoppingListManager | build lists, apply collection, prevent over-collection |
| TrolleyManager | trolley contents (product id → qty), capacity |
| ShoppingSessionManager | combines shelf → list → trolley for a pick or return |
| ProduceScaleService | deterministic weights, targets, labels |
| BarcodeScannerService | barcode → product resolution |
| CheckoutService | conveyor units, scanning, receipt, totals, no duplicates |
| CheckoutValidator | gate before payment & completion |
| PaymentSimulationService | coins/notes/card, change, completes once |
| BaggingService | bag assignment, heavy/fragile rule (Explorer) |
| CustomerManager | cast, families, stories |
| MissionManager | 100+ missions, unlock order, step flow |
| MissionValidator | static validation of every mission |
| StoreProgressionManager | department unlocks, upgrades, decorations |
| RewardManager | coins/stars/stickers/badges, awards each mission only once |
| SaveGameManager | Hive persistence, schema version, migration |
| AudioManager | SFX, music, narration, toggles |

## Product identity
A `productId` is the only key used through the whole lifecycle. Shelves, the warehouse,
trolleys, checkout units, receipt lines, bag contents and list items all hold `productId` plus
a quantity. None of them copy the product data.

```
DELIVERY BOX ──open──▶ WAREHOUSE[productId] ──restock──▶ SHELF SLOT[productId]
   ──pick──▶ TROLLEY[productId] ──unload──▶ CONVEYOR UNIT(unitId, productId)
   ──scan──▶ RECEIPT LINE[productId] ──pay──▶ BAG[productId] ──hand over──▶ CUSTOMER
```

## Folder layout
`lib/app` (app, router, theme) · `lib/core` (sketch renderer, audio, storage, layout, haptics)
· `lib/features/<feature>/{data,domain,presentation}` · `lib/shared/widgets`.

## Offline
No network calls exist in the code base. All data ships in the binary.
