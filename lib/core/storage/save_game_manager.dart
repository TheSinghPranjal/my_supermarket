import 'dart:async';
import 'dart:convert';

import 'package:hive_ce/hive.dart';

import '../../features/game/application/game_services.dart';
import '../../features/game/domain/game_state.dart';
import '../../features/progression/domain/store_progress.dart';
import '../../features/shelves/domain/entities/shelf.dart';
import '../../features/warehouse/domain/warehouse.dart';
import '../utilities/json.dart';

/// Minimal key/value store so tests can run without Hive.
abstract class SaveStore {
  String? read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class MemorySaveStore implements SaveStore {
  final Map<String, String> data = {};
  @override
  String? read(String key) => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
  @override
  Future<void> delete(String key) async => data.remove(key);
}

class HiveSaveStore implements SaveStore {
  HiveSaveStore(this.box);
  final Box<String> box;
  static const boxName = 'my_supermarket_save';

  static Future<HiveSaveStore> open() async => HiveSaveStore(await Hive.openBox<String>(boxName));

  @override
  String? read(String key) => box.get(key);
  @override
  Future<void> write(String key, String value) => box.put(key, value);
  @override
  Future<void> delete(String key) => box.delete(key);
}

/// Serialises the whole [GameState] as one versioned JSON document.
class SaveGameManager {
  SaveGameManager(this.store, this.services);
  final SaveStore store;
  final GameServices services;

  static const key = 'game_state';
  static const backupKey = 'game_state_backup';
  static const version = 1;
  Timer? _debounce;
  GameState? _pending;

  /// A brand-new store: full shelves and 6 of everything in the backroom.
  GameState freshState() => GameState(
        progress: const StoreProgress(),
        shelves: services.layout.shelves,
        warehouse: WarehouseState(stock: {for (final p in services.catalog.products) p.productId: 6}),
      );

  GameState load() {
    final raw = store.read(key);
    if (raw == null) return freshState();
    try {
      return decode(raw);
    } catch (_) {
      // Never crash on a bad save: keep a copy and start fresh.
      store.write(backupKey, raw);
      return freshState();
    }
  }

  String encode(GameState s) => jsonEncode({
        'version': version,
        'progress': s.progress.toJson(),
        'shelves': {
          for (final shelf in s.shelves.values)
            for (final slot in shelf.shelfSlots) slot.slotId: slot.quantity,
        },
        'warehouse': s.warehouse.toJson(),
        'run': s.run?.toJson(),
      });

  GameState decode(String raw) {
    final j = (jsonDecode(raw) as Map).cast<String, Object?>();
    if (j['version'] != version) throw const FormatException('Unknown save version');
    final progress = StoreProgress.fromJson((j['progress'] as Map).cast<String, Object?>());
    final qty = intMap(j['shelves']);
    // Rebuild the planogram from the current layout, apply saved quantities.
    final shelves = <String, Shelf>{};
    for (final shelf in services.layout.shelves.values) {
      final cap = services.progression.capacityFor(shelf, progress.storeUpgrades);
      shelves[shelf.shelfId] = shelf.copyWith(capacity: cap, slots: [
        for (final slot in shelf.shelfSlots)
          slot.withQuantity((qty[slot.slotId] ?? slot.quantity).clamp(0, cap)),
      ]);
    }
    final warehouse = WarehouseState.fromJson((j['warehouse'] as Map).cast<String, Object?>(), services.catalog);
    MissionRun? run;
    if (j['run'] is Map) {
      final r = MissionRun.fromJson((j['run'] as Map).cast<String, Object?>());
      final missionOk = r.missionId == null || services.missions.byId(r.missionId!) != null;
      if (missionOk && r.isConsistentWith(services.catalog)) run = r;
    }
    return GameState(progress: progress, shelves: shelves, warehouse: warehouse, run: run);
  }

  /// Debounced save after every successful action.
  void scheduleSave(GameState s) {
    _pending = s;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), flush);
  }

  Future<void> flush() async {
    _debounce?.cancel();
    final s = _pending;
    _pending = null;
    if (s != null) await store.write(key, encode(s));
  }

  Future<void> saveNow(GameState s) async {
    _pending = s;
    await flush();
  }

  Future<void> wipe() async {
    _debounce?.cancel();
    _pending = null;
    await store.delete(key);
  }
}
