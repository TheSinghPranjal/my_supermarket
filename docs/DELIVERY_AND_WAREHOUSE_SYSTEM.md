# Delivery & Warehouse System

```
truck arrives (drive-in animation) → tap cargo door → boxes in truck
 → drag each box to storage racks (state: stored)
 → tap box to open (flaps animation) → contents pop out → WarehouseState.stock += contents
 → all opened → “Restock shelves” → RestockScreen
```
* Delivery boxes are illustrated per category (fruit, vegetable, bakery, dairy, drinks,
  snacks, household, toys, pantry, frozen).
* RestockScreen: the target shelf with its empty slots, and a backroom tray of products.
  Drag a product onto a slot: `ShelfRestockService.restock` validates category → snap +
  sparkle, warehouse−1, shelf+1. Wrong shelf → bounce back + hint.
* Mission setup `emptySlots` lowers the target shelf’s stock (“the shoppers bought lots
  today!”) so that there is always something to restock.
* There is no truck-driving physics; the truck is a scene transition.
