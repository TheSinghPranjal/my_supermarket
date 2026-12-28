# Game Design Document – My Supermarket: Little Shop Manager

**Audience:** ages 3–8 · **Platforms:** Android, iOS, landscape 16:9 · **Offline**

## Core loop
CUSTOMER ARRIVES → SHOPPING LIST → FIND PRODUCTS → ADD TO TROLLEY → (WEIGH) → CHECKOUT/SCAN →
PAYMENT → PACK BAGS → CUSTOMER LEAVES HAPPY → REWARDS → IMPROVE STORE

## Pillars
1. **Real systems, gentle rules.** Stock, lists, checkout and money are simulated for real,
   and mistakes are only ever met with friendly hints.
2. **No pressure.** There are no timers, customers never get angry, there are no fail states,
   and there are no ads or purchases.
3. **Picture-book world.** Everything uses the same hand-drawn watercolour style.

## Modes
* **Little Shop Manager:** 105 missions in 7 chapters.
* **Free Shopping:** pick any open department, shop, play cashier, restock, play mini-games.
  There are no objectives.

## Age profiles
| | Junior (3–5) | Explorer (5–8) |
|---|---|---|
| List | pictures only, ≤3 lines, qty ≤3 | quantities, up to 8 lines |
| Checkout | “Auto-scan” helper available | scan every unit |
| Weighing | fill the picture gauge | grams / kg readout + target |
| Payment | tap matching coin pictures / auto-pay | count coins, give change |
| Bagging | colour-matched bags | + heavy-before-fragile hint |

Parents switch the profile in Settings (parent gate). Maths is never required: every money
or weighing step has a “Help me” button that completes it.

## Departments
Fruit & Veg, Bakery, Dairy (start) → Drinks (after M20) → Pantry (M22) → Snacks (M25) →
Frozen (M32) → Household (M60) → Toys & Stationery (M70).

## Progression
Coins and stars from missions buy upgrades (bigger shelves, fridge, trolley, second checkout,
bigger warehouse, second floor) and decorations (flowers, balloons, bunting, window art,
floors, shelf paint, seasonal display). All of them are drawn in the store.

## Rewards
Each mission gives 3 stars, coins scaled by list size, and a customer thank-you sticker the
first time. Badges are earned at milestones (see MISSION_AND_LEVEL_DESIGN.md).
