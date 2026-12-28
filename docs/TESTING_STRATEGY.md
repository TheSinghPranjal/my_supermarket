# Testing Strategy

| Layer | Tool | Files |
|---|---|---|
| Domain services | `flutter test` unit tests | `test/domain/*_test.dart` |
| Missions | validator over all missions + simulated play-through of every mission | `test/missions_test.dart` |
| Controller | full flow with in-memory storage | `test/controller_test.dart` |
| Persistence | round-trip JSON, corrupt data recovery | `test/save_game_test.dart` |
| Widgets | landscape 1920×1080 and 1334×750 rendering of every screen; drag & tap interactions | `test/widgets/*_test.dart` |

## Key assertions
* Product ids/barcodes are unique, prices are valid, and art recipes resolve.
* A shelf never goes negative; wrong-category placement is rejected; capacity is respected.
* The list cannot collect more than required; removing an item updates the list.
* A scan duplicate is rejected; an invalid barcode is rejected; the subtotal is exact.
* Payment completes once; change is exact; help fills the exact amount.
* Bagging: wrong bag is rejected; heavy on fragile is rejected (Explorer); all units are bagged.
* **Every one of the 105 missions is played to completion by an automated bot** through
  the real controller, in both Junior and Explorer modes. Rewards are granted only once.

CI command: `flutter analyze && flutter test`.
