import 'package:flutter_test/flutter_test.dart';
import 'package:my_supermarket/features/minigames/domain/flower_stall.dart';

void main() {
  test('junior requests are one colour, 1-3 stems', () {
    for (var r = 0; r < 20; r++) {
      final req = FlowerStallService.requestFor(r, junior: true);
      expect(req.wanted.length, 1);
      expect(req.total, inInclusiveRange(1, 3));
    }
  });

  test('explorer requests use 2-3 distinct colours and at most 5 stems', () {
    for (var r = 0; r < 20; r++) {
      final req = FlowerStallService.requestFor(r, junior: false);
      expect(req.wanted.length, inInclusiveRange(2, 3));
      expect(req.total, inInclusiveRange(2, 5));
    }
  });

  test('requests are deterministic', () {
    expect(FlowerStallService.requestFor(4, junior: false).wanted,
        FlowerStallService.requestFor(4, junior: false).wanted);
  });

  test('adding flowers: unwanted and extra stems are refused, never removed', () {
    const req = BouquetRequest({FlowerColor.pink: 2, FlowerColor.yellow: 1});
    var b = <FlowerColor>[];
    FlowerOutcome o;
    (b, o) = FlowerStallService.add(req, b, FlowerColor.blue);
    expect(o, FlowerOutcome.notWanted);
    expect(b, isEmpty);
    (b, o) = FlowerStallService.add(req, b, FlowerColor.pink);
    expect(o, FlowerOutcome.added);
    (b, o) = FlowerStallService.add(req, b, FlowerColor.yellow);
    expect(o, FlowerOutcome.added);
    (b, o) = FlowerStallService.add(req, b, FlowerColor.yellow);
    expect(o, FlowerOutcome.enough);
    expect(b.length, 2);
    (b, o) = FlowerStallService.add(req, b, FlowerColor.pink);
    expect(o, FlowerOutcome.complete);
    expect(FlowerStallService.matches(req, b), isTrue);
  });
}
