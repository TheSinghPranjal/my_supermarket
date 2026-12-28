# Bagging System

| Bag | Colour | Categories |
|---|---|---|
| Fresh | produce green | fruit, vegetable |
| Bakery & Snacks | cheese yellow | bakery, snack |
| Cold | sky blue | dairy, frozen, beverage |
| Home & More | soft purple | pantry, household, toy, stationery, party |

Only bags for the categories in the order appear. Each bag holds up to 10 items; if more are
needed, a second bag of the same type appears.

## Rules (BaggingService.place)
* Wrong bag → `wrongBag` (gentle hint showing the right colour).
* Explorer: placing a **heavy** item on top of a **fragile** item → `heavyOnFragile` hint,
  and the item is not placed.
* All units bagged → handle-fold animation → `handOver()` → customer thankful.
