import 'dart:ui' show Color;

import '../../../core/sketch/palette.dart';

enum FlowerColor { pink, yellow, purple, red, blue }

extension FlowerColorX on FlowerColor {
  Color get color => switch (this) {
        FlowerColor.pink => Palette.pink,
        FlowerColor.yellow => Palette.sun,
        FlowerColor.purple => Palette.purple,
        FlowerColor.red => Palette.tomato,
        FlowerColor.blue => Palette.sky,
      };

  String get label => name;
}

/// What a customer asks for: colour → how many stems.
class BouquetRequest {
  const BouquetRequest(this.wanted);
  final Map<FlowerColor, int> wanted;

  int get total => wanted.values.fold(0, (a, b) => a + b);

  String describe() => [
        for (final e in wanted.entries) '${e.value} ${e.key.label}',
      ].join(' and ');
}

enum FlowerOutcome { added, notWanted, enough, complete }

/// Rules for the flower stall. Pure and deterministic (no timers, no fails).
abstract final class FlowerStallService {
  /// The [round]-th request. Junior: one colour, 1–3 stems.
  /// Explorer: two or three colours, up to 5 stems.
  static BouquetRequest requestFor(int round, {required bool junior}) {
    const colors = FlowerColor.values;
    final first = colors[(round * 2) % colors.length];
    if (junior) return BouquetRequest({first: 1 + round % 3});
    final second = colors[(round * 2 + 1) % colors.length];
    final wanted = <FlowerColor, int>{first: 1 + round % 2, second: 1 + (round + 1) % 2};
    if (round % 3 == 2) wanted[colors[(round * 2 + 3) % colors.length]] = 1;
    return BouquetRequest(wanted);
  }

  static int countOf(List<FlowerColor> bouquet, FlowerColor c) => bouquet.where((x) => x == c).length;

  static bool matches(BouquetRequest r, List<FlowerColor> bouquet) =>
      bouquet.length == r.total && r.wanted.entries.every((e) => countOf(bouquet, e.key) == e.value);

  /// Adds one stem if it is wanted and not already enough.
  static (List<FlowerColor>, FlowerOutcome) add(BouquetRequest r, List<FlowerColor> bouquet, FlowerColor c) {
    final want = r.wanted[c] ?? 0;
    if (want == 0) return (bouquet, FlowerOutcome.notWanted);
    if (countOf(bouquet, c) >= want) return (bouquet, FlowerOutcome.enough);
    final next = [...bouquet, c];
    return (next, matches(r, next) ? FlowerOutcome.complete : FlowerOutcome.added);
  }
}
