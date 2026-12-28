# Mission & Level Design

105 missions, defined in `lib/features/missions/data/missions_data.dart` and validated at
start-up (debug) and in `test/missions_test.dart`.

## Mission model
`missionId, number, chapter, title, story, orders[{customerId, list}], requiredActivities,
allowedDepartments (derived), difficulty (1–5), paymentMethod, setup, reward, unlockConditions
(previous mission completed)`.

Activities: `shop, weigh, scan, pay, bag, delivery, restock, sort, clean, giftWrap, claw,
popcorn, decorate, samples, flowers`.

* **samples** (bakery tasting): tap a bakery treat 3 times to cut it into 4 pieces, then
  drag or tap a piece to each waiting customer. Needs `taskProducts` (bakery only) and a count.
  Used in missions 37 and 67.
* **flowers** (flower stall): each customer shows a picture request (Junior: one colour, 1–3
  stems; Explorer: 2–3 colours, up to 5). Unwanted or extra stems are gently refused. Wrap and
  hand over when it matches. Needs a count. Used in missions 81 and 89.

## Chapters
| Levels | Chapter | Focus |
|---|---|---|
| 1–10 | First Shopping Trip | 1–3 items, navigation, trolley, first simple checkout (L8+) |
| 11–20 | Fruits & Bakery | quantities, bakery, first weighing (L16+) |
| 21–35 | Grocery Explorer | drinks, pantry, snacks, frozen; 4–6 lines |
| 36–50 | Shelf Master | deliveries, box opening, restocking, sorting, fridge, cleaning |
| 51–65 | Checkout Champion | scanner, weighing, receipt, coins/notes/card/change, bagging |
| 66–80 | Supermarket Manager | 2–3 customer queues, bigger orders, warehouse, toys unlock |
| 81–105 | Super Store Challenge | birthday, flower stall, school, picnic, household, toys, gift wrap, claw, popcorn, decorating, delivery |

## Validation (MissionValidator)
1. Every list product exists in the catalogue.
2. Every product's department is unlocked **before** the mission (unlock mission < number).
3. Quantities are 1–6 and total units fit the default trolley capacity.
4. Restock/delivery missions name a valid shelf whose categories match the delivered products.
5. Mission numbers are 1..N with no gaps, and ids are unique.
6. Activity order is legal (scan before pay before bag; weigh after shop).
7. At least 100 missions exist.

## Rewards
Coins = 4 + 2 × units (+5 per extra customer) · stars = 3 · first completion also gives the
customer sticker. Replaying gives coins and stars again, but stickers, badges and first-time
bonuses are not repeated.

## Badges
First Shopping Trip (M1) · Fruit Expert (10 fruit missions) · Bakery Helper (5 bakery orders)
· Checkout Helper (first scan) · Best Bag Packer (10 bagging) · Shelf Organizer (first
restock) · Super Stocker (10 restocks) · Happy Customer Hero (50 missions).
