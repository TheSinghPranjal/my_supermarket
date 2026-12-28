# Supermarket Layout

## World map (Store Map screen, left → right)
```
 [ENTRANCE] → [FRUIT & VEG] [BAKERY]  [DAIRY]   [DRINKS]
              [PANTRY]      [SNACKS]  [FROZEN]  [HOUSEHOLD] [TOYS]
 [CHECKOUT 1][CHECKOUT 2*]                         [WAREHOUSE ← TRUCK BAY]
```
Each tile shows its illustration, lock state ("after level N"), stock meter and a ★ marker
when the active mission needs it.

## Gameplay screen grid (reference 1920×1080, scaled with LayoutBuilder)
```
┌──────────┬────────────────────────────────┬──────────┐
│ CUSTOMER │  AISLE / SHELVES (scroll ↔)    │ TROLLEY  │
│ + bubble │  interactive products          │ contents │
│ LIST     │                                │ progress │
│ 22%      │  56%                           │ 22%      │
├──────────┴────────────────────────────────┴──────────┤
│  department tabs · trolley · checkout · tools  (14%) │
└──────────────────────────────────────────────────────┘
```
* **Checkout, weighing, payment, bagging, truck bay and restock** each have their own
  full-scene illustration.
* Swiping left/right in the aisle moves to the neighbouring unlocked department.

## Department fixtures
| Department | Fixture | Interaction |
|---|---|---|
| Fruit & Veg | wooden crates on stepped stand | pick, weigh later |
| Bakery | wooden shelves + baskets | pick |
| Dairy | glass-door fridge | tap to open door, pick |
| Drinks | tall shelves | pick |
| Snacks / Pantry / Household / Toys | wooden shelves | pick |
| Frozen | freezer chest with lid | tap lid open/close, pick |
