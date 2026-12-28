# My Supermarket – Little Shop Manager

A cosy, hand-drawn supermarket game for children aged 3–8 (Android and iOS, landscape).
Children help animal customers shop, weigh fruit, scan items, take pretend Happy Coins,
pack bags, unload the delivery truck, refill shelves and grow their own shop.

All artwork is drawn in code in a watercolour-and-pencil sketch style (no image files, no emoji),
so every product, character and fixture shares one consistent, colourful look.

## Run it

```bash
flutter pub get
flutter run                 # a phone or tablet in landscape
flutter test                # 137 domain, mission and widget tests
flutter test tool/screen_preview_test.dart   # renders every screen to build/screens/*.png
flutter test tool/art_preview_test.dart      # renders art sheets to build/art_preview/*.png
python3 tools/generate_audio.py              # regenerates the original sound effects
```

## What's inside

| Area | Where |
|---|---|
| Sketch art toolkit (pencil lines, watercolour washes, picture cache) | `lib/core/sketch/` |
| Shop backdrop, shelves and buttons, cut from `assets/source/bakery.png` | `tools/build_shop_art.py` → `assets/images/aisle/` |
| Fruit, vegetables and small icons, cut from `assets/source/aisle.png` | `tools/build_aisle_art.py` → `assets/images/aisle/` |
| Bakery and dairy goods, cut from `assets/source/{bakery,dairy}.png` | `tools/build_goods_art.py` → `assets/images/aisle/` |
| Level popup, cut from `assets/source/briefing.png` | `tools/build_briefing_art.py` → `assets/images/briefing/` |
| Scanning counter, cut from `assets/source/scan.png` (lamps from `scan_done.png`) | `tools/build_scan_art.py` → `assets/images/scan/` |
| Bagging counter, cut from `assets/source/bag.png` | `tools/build_bag_art.py` → `assets/images/bag/` |
| Weighing counter, cut from `assets/source/weigh.png` | `tools/build_weigh_art.py` → `assets/images/weigh/` |
| Moving customers and the pointing glove, cut from the supplied pictures | `tools/build_people_art.py` → `assets/images/people/` |
| Payment counter, cut from `assets/source/paid.png` | `tools/build_paid_art.py` → `assets/images/paid/` |
| Level Complete screen, cut from `assets/source/reward.png` | `tools/build_reward_art.py` → `assets/images/reward/` |
| 83 products, 9 departments, shelves with fixed planograms | `lib/features/products`, `departments`, `shelves` |
| 10 customers + Pip the cashier, 10 poses each | `lib/features/customers` |
| Shopping lists, trolley, weighing, scanning, checkout validation | `shopping`, `trolley`, `weighing`, `checkout` |
| Pretend payment (coins, notes, Happy Card, giving change) | `payment` |
| Bagging rules (fresh / bakery & snacks / cold / home, heavy-first) | `bagging` |
| Delivery truck, store room, restocking | `warehouse`, `delivery`, `shelves` |
| 105 validated missions in 7 chapters | `missions` |
| Coins, stars, stickers, badges, upgrades, decorations | `progression`, `decoration` |
| Mini-games: sorting, cleaning, toy claw, popcorn, gift wrap, bakery samples, flower stall, decorate | `minigames` |
| One controller owning all game state; debounced local Hive save | `game/application`, `core/storage` |

Design documents live in [`docs/`](docs/).

## Child safety

* Happy Coins are fictional. No real payments, purchases, card numbers, PINs or bank links.
* No ads, chat, accounts, analytics, location or network access (no INTERNET permission).
* Settings sit behind a grown-up gate. No timers, no penalties; customers are never angry.
* Progress is saved only on the device.

## Credits

* Font: Patrick Hand, © Patrick Wagesreiter, SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
* All illustrations, characters and sounds are original and generated in this repository.
