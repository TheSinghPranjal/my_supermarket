# Save Game Specification

* Store: Hive box `my_supermarket_save`, key `game_state`, value = JSON string.
* Schema: `{"version": 1, "progress": {...}, "shelves": {...}, "warehouse": {...},
  "run": {...}|null}`.
* Saved after every successful controller action (debounced 250 ms). The save is flushed
  immediately when the app is paused or detached (`AppLifecycleListener`).
* Restore: on launch, the saved state is loaded. `run` restores the exact step: list, trolley,
  weighed items, scanned units, inserted money, bag contents and task progress. **Continue**
  routes to the step's screen.
* Corrupt or unknown version: the save is moved aside to `game_state_backup` and a new game
  starts, so the app never crashes on bad data.
* Missing products (catalogue changes): unknown ids are dropped on load (`sanitize`).
* Persisted: everything listed in Part 31 of the brief, including settings and tutorial flags.
