# Shelf & Inventory Specification

## Generation
`shelf_layout_data.dart` builds the shelves from the department product lists: products are
chunked into shelves of up to 5 slots, with one product per slot. Widgets never hard-code
placement.

## Capacity
* Base slot capacity: 6.
* `bigger_shelves` upgrade: +2 (ambient shelves).
* `bigger_fridge` upgrade: +2 (chilled & frozen shelves).

## Operations (ShelfInventoryService)
| Op | Rule |
|---|---|
| take(shelfId, slot) | fails if quantity is 0; quantity−1; never negative |
| returnItem(productId) | goes back to its home slot (capped at capacity, surplus → warehouse) |
| place(shelfId, slot, productId) | product category ∈ shelf.allowedCategories; slot empty or same product; below capacity |
| stockState | full (= cap) · ok (≥ 50%) · low (> 0) · empty (0) |
| needsRestock | any slot low or empty |

## Warehouse (backroom)
`WarehouseState.stock[productId]` starts at 6 per product. Opening a delivery box adds its
contents. Restocking moves one unit from the warehouse to a shelf slot.

## Never stuck
If a needed product is empty on the shelf and in the warehouse, the aisle shows a
**“Call the delivery truck”** button. It queues a free box with that product, so every
mission stays completable.
