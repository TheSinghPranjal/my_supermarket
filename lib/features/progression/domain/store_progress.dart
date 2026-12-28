import '../../../core/utilities/json.dart';

enum AgeMode { junior, explorer }

class GameSettings {
  const GameSettings({
    this.music = true,
    this.sfx = true,
    this.voice = false,
    this.haptics = true,
    this.masterMute = false,
    this.autoCheckoutHelper = true,
  });

  final bool music, sfx, voice, haptics, masterMute;

  /// Junior helper: show "Auto-scan" / "Pay for me" buttons.
  final bool autoCheckoutHelper;

  GameSettings copyWith({bool? music, bool? sfx, bool? voice, bool? haptics, bool? masterMute, bool? autoCheckoutHelper}) =>
      GameSettings(
        music: music ?? this.music,
        sfx: sfx ?? this.sfx,
        voice: voice ?? this.voice,
        haptics: haptics ?? this.haptics,
        masterMute: masterMute ?? this.masterMute,
        autoCheckoutHelper: autoCheckoutHelper ?? this.autoCheckoutHelper,
      );

  Map<String, Object?> toJson() => {
        'music': music,
        'sfx': sfx,
        'voice': voice,
        'haptics': haptics,
        'mute': masterMute,
        'auto': autoCheckoutHelper,
      };

  static GameSettings fromJson(Map<String, Object?> j) => GameSettings(
        music: j['music'] != false,
        sfx: j['sfx'] != false,
        voice: j['voice'] == true,
        haptics: j['haptics'] != false,
        masterMute: j['mute'] == true,
        autoCheckoutHelper: j['auto'] != false,
      );
}

/// Long-term progress (coins, stars, unlocks, collectibles, settings).
class StoreProgress {
  const StoreProgress({
    this.coins = 0,
    this.stars = 0,
    this.completedMissions = const {},
    this.stickers = const {},
    this.badges = const {},
    this.storeUpgrades = const {},
    this.decorationItems = const {},
    this.placedDecorations = const {},
    this.unlockedDepartments = const {'produce', 'bakery', 'dairy'},
    this.stats = const {},
    this.settings = const GameSettings(),
    this.ageMode = AgeMode.explorer,
    this.tutorialsSeen = const {},
    this.floorStyle = 0,
    this.shelfPaint = 'wood',
  });

  final int coins;
  final int stars;

  /// Mission number → times completed.
  final Map<String, int> completedMissions;
  final Set<String> stickers;
  final Set<String> badges;
  final Set<String> storeUpgrades;
  final Set<String> decorationItems;
  final Set<String> placedDecorations;
  final Set<String> unlockedDepartments;
  final Map<String, int> stats;
  final GameSettings settings;
  final AgeMode ageMode;
  final Set<String> tutorialsSeen;
  final int floorStyle;
  final String shelfPaint;

  Set<int> get completedNumbers => completedMissions.keys.map(int.parse).toSet();
  int get highestCompleted => completedNumbers.fold(0, (a, b) => b > a ? b : a);
  bool hasCompleted(int n) => completedMissions.containsKey('$n');
  bool get isJunior => ageMode == AgeMode.junior;
  int stat(String k) => stats[k] ?? 0;

  StoreProgress copyWith({
    int? coins,
    int? stars,
    Map<String, int>? completedMissions,
    Set<String>? stickers,
    Set<String>? badges,
    Set<String>? storeUpgrades,
    Set<String>? decorationItems,
    Set<String>? placedDecorations,
    Set<String>? unlockedDepartments,
    Map<String, int>? stats,
    GameSettings? settings,
    AgeMode? ageMode,
    Set<String>? tutorialsSeen,
    int? floorStyle,
    String? shelfPaint,
  }) =>
      StoreProgress(
        coins: coins ?? this.coins,
        stars: stars ?? this.stars,
        completedMissions: completedMissions ?? this.completedMissions,
        stickers: stickers ?? this.stickers,
        badges: badges ?? this.badges,
        storeUpgrades: storeUpgrades ?? this.storeUpgrades,
        decorationItems: decorationItems ?? this.decorationItems,
        placedDecorations: placedDecorations ?? this.placedDecorations,
        unlockedDepartments: unlockedDepartments ?? this.unlockedDepartments,
        stats: stats ?? this.stats,
        settings: settings ?? this.settings,
        ageMode: ageMode ?? this.ageMode,
        tutorialsSeen: tutorialsSeen ?? this.tutorialsSeen,
        floorStyle: floorStyle ?? this.floorStyle,
        shelfPaint: shelfPaint ?? this.shelfPaint,
      );

  StoreProgress addStat(String k, [int by = 1]) => copyWith(stats: {...stats, k: stat(k) + by});

  Map<String, Object?> toJson() => {
        'coins': coins,
        'stars': stars,
        'done': completedMissions,
        'stickers': stickers.toList(),
        'badges': badges.toList(),
        'upgrades': storeUpgrades.toList(),
        'decor': decorationItems.toList(),
        'placed': placedDecorations.toList(),
        'depts': unlockedDepartments.toList(),
        'stats': stats,
        'settings': settings.toJson(),
        'age': ageMode.name,
        'tut': tutorialsSeen.toList(),
        'floor': floorStyle,
        'paint': shelfPaint,
      };

  static StoreProgress fromJson(Map<String, Object?> j) => StoreProgress(
        coins: (j['coins'] as num?)?.toInt() ?? 0,
        stars: (j['stars'] as num?)?.toInt() ?? 0,
        completedMissions: intMap(j['done']),
        stickers: stringSet(j['stickers']),
        badges: stringSet(j['badges']),
        storeUpgrades: stringSet(j['upgrades']),
        decorationItems: stringSet(j['decor']),
        placedDecorations: stringSet(j['placed']),
        unlockedDepartments: {'produce', 'bakery', 'dairy', ...stringSet(j['depts'])},
        stats: intMap(j['stats']),
        settings: j['settings'] is Map
            ? GameSettings.fromJson((j['settings'] as Map).cast<String, Object?>())
            : const GameSettings(),
        ageMode: enumByName(AgeMode.values, j['age'], AgeMode.explorer),
        tutorialsSeen: stringSet(j['tut']),
        floorStyle: (j['floor'] as num?)?.toInt() ?? 0,
        shelfPaint: j['paint']?.toString() ?? 'wood',
      );
}
