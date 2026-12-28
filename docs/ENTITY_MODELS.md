# Entity Models

All entities are immutable Dart classes with `copyWith`, `toJson` and `fromJson`
(`lib/features/**/domain/entities`). Quantities are non-negative `int`s.

| Entity | Fields |
|---|---|
| ProductDefinition | productId, name, category, subcategory, assetPath, packageVariant, barcodeId, priceValue, weightable, unitWeightGrams, storageType, defaultShelfId, unlockLevel, heavy, fragile, art (ProductArtSpec) |
| Department | departmentId, name, iconPath, backgroundAsset, shelfIds, productCategories, fixture, unlockAfterMission |
| Shelf | shelfId, departmentId, shelfCapacity (per slot), allowedCategories, shelfSlots, decoration · derived: currentStock, shelfState (full / low / empty) |
| ShelfSlot | slotId, productId, quantity, position (index) · derived: stockState |
| Customer | customerId, characterId, familyId, name, customerType, animationProfile, story |
| ShoppingList | listId, customerId, requestedItems, status · derived: completedItems |
| ShoppingListItem | productId, requiredQuantity, collectedQuantity · derived: completed |
| ShoppingTrolley | trolleyId, collectedProducts (Map productId→qty), capacity · derived: itemCount |
| ShoppingSession | sessionId, customerId, shoppingList, trolley, currentDepartment, status, extras |
| WeighingState | weighedProducts (productId→grams), labels |
| CheckoutSession | checkoutId, shoppingSessionId, units (unitId, productId, scanned), scannedItems, weighedItems, subtotal, paymentState, receipt |
| PaymentSimulation | paymentMethod, totalValue, amountGiven, inserted pieces, changeDue, changeGiven, completed |
| ShoppingBag | bagId, category, products (ordered), capacity |
| BaggingState | bags, unpacked unit ids, handedOver |
| DeliveryBox | boxId, category, contents (productId→qty), state (inTruck / stored / opened) |
| WarehouseState | stock (productId→qty), boxes, truckState |
| SupermarketMission | missionId, number, chapter, title, story, orders (customerId + list), requiredActivities, allowedDepartments, difficulty, paymentMethod, setup, reward, unlockConditions |
| StoreProgress | unlockedDepartments, completedMissions, coins, stars, stickers, badges, storeUpgrades, decorationItems, settings, ageMode, tutorialDone |
| MissionRun | runId, missionId?, orders, orderIndex, stepIndex, session, weighing, checkout, payment, bagging, task |
