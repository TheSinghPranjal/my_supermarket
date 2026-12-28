import '../../../core/utilities/json.dart';

/// Happy Coins denominations (fictional currency).
const coinValues = [1, 2, 5];
const noteValues = [10, 20];
const allMoneyValues = [20, 10, 5, 2, 1];

enum PaymentMethod { auto, coins, notes, card, change }

extension PaymentMethodX on PaymentMethod {
  String get label => switch (this) {
        PaymentMethod.auto => 'Customer pays',
        PaymentMethod.coins => 'Coins',
        PaymentMethod.notes => 'Notes',
        PaymentMethod.card => 'Happy Card',
        PaymentMethod.change => 'Give change',
      };
}

class PaymentSimulation {
  const PaymentSimulation({
    required this.paymentMethod,
    required this.totalValue,
    this.inserted = const [],
    this.customerGave = 0,
    this.changeGiven = const [],
    this.cardTapped = false,
    this.completed = false,
  });

  final PaymentMethod paymentMethod;
  final int totalValue;

  /// Pieces moved from the customer's purse into the drawer.
  final List<int> inserted;

  /// For the "change" activity: the note the customer hands over.
  final int customerGave;

  /// Pieces the player takes out of the drawer as change.
  final List<int> changeGiven;
  final bool cardTapped;
  final bool completed;

  int get amountGiven => switch (paymentMethod) {
        PaymentMethod.change => customerGave,
        PaymentMethod.coins || PaymentMethod.notes => inserted.fold(0, (a, b) => a + b),
        _ => totalValue,
      };

  int get changeDue => (amountGiven - totalValue).clamp(0, 1 << 30);
  int get changeSelected => changeGiven.fold(0, (a, b) => a + b);
  int get stillToPay => (totalValue - amountGiven).clamp(0, 1 << 30);

  PaymentSimulation copyWith({
    List<int>? inserted,
    List<int>? changeGiven,
    bool? cardTapped,
    bool? completed,
  }) =>
      PaymentSimulation(
        paymentMethod: paymentMethod,
        totalValue: totalValue,
        inserted: inserted ?? this.inserted,
        customerGave: customerGave,
        changeGiven: changeGiven ?? this.changeGiven,
        cardTapped: cardTapped ?? this.cardTapped,
        completed: completed ?? this.completed,
      );

  Map<String, Object?> toJson() => {
        'm': paymentMethod.name,
        't': totalValue,
        'i': inserted,
        'g': customerGave,
        'c': changeGiven,
        'card': cardTapped,
        'done': completed,
      };

  static PaymentSimulation fromJson(Map<String, Object?> j) => PaymentSimulation(
        paymentMethod: enumByName(PaymentMethod.values, j['m'], PaymentMethod.auto),
        totalValue: (j['t'] as num).toInt(),
        inserted: [for (final v in (j['i'] as List? ?? const [])) (v as num).toInt()],
        customerGave: (j['g'] as num?)?.toInt() ?? 0,
        changeGiven: [for (final v in (j['c'] as List? ?? const [])) (v as num).toInt()],
        cardTapped: j['card'] == true,
        completed: j['done'] == true,
      );
}

enum PaymentOutcome {
  accepted,
  needMore,
  exact,
  tooMuch,
  cardApproved,
  completed,
  alreadyComplete,
  notReady,
  wrongMethod,
}

class PaymentResult {
  const PaymentResult(this.payment, this.outcome);
  final PaymentSimulation payment;
  final PaymentOutcome outcome;
}

/// Pretend payments only: no real money, cards, numbers or networks.
class PaymentSimulationService {
  const PaymentSimulationService();

  PaymentSimulation start(PaymentMethod method, int total) => PaymentSimulation(
        paymentMethod: method,
        totalValue: total,
        customerGave: method == PaymentMethod.change ? noteFor(total) : 0,
      );

  /// The note a customer hands over in the change activity: the next 10
  /// above the total, so there is always some change to count (1–10).
  int noteFor(int total) => (total ~/ 10 + 1) * 10;

  /// Largest-first breakdown of [amount] into Happy Coin pieces.
  List<int> breakdown(int amount, [List<int> values = allMoneyValues]) {
    final sorted = [...values]..sort((a, b) => b.compareTo(a));
    final out = <int>[];
    var left = amount;
    for (final v in sorted) {
      while (left >= v) {
        out.add(v);
        left -= v;
      }
    }
    return out;
  }

  /// Denominations offered for a method.
  List<int> purseFor(PaymentMethod m) => switch (m) {
        PaymentMethod.coins => coinValues,
        PaymentMethod.notes => [...noteValues, ...coinValues],
        PaymentMethod.change => coinValues,
        _ => const [],
      };

  PaymentResult insert(PaymentSimulation p, int value) {
    if (p.completed) return PaymentResult(p, PaymentOutcome.alreadyComplete);
    if (p.paymentMethod != PaymentMethod.coins && p.paymentMethod != PaymentMethod.notes) {
      return PaymentResult(p, PaymentOutcome.wrongMethod);
    }
    if (p.amountGiven >= p.totalValue) return PaymentResult(p, PaymentOutcome.tooMuch);
    final next = p.copyWith(inserted: [...p.inserted, value]);
    if (next.amountGiven == next.totalValue) return PaymentResult(next, PaymentOutcome.exact);
    if (next.amountGiven > next.totalValue) return PaymentResult(next, PaymentOutcome.accepted);
    return PaymentResult(next, PaymentOutcome.needMore);
  }

  PaymentSimulation removeLast(PaymentSimulation p) => p.completed || p.inserted.isEmpty
      ? p
      : p.copyWith(inserted: p.inserted.sublist(0, p.inserted.length - 1));

  PaymentResult tapCard(PaymentSimulation p) {
    if (p.completed) return PaymentResult(p, PaymentOutcome.alreadyComplete);
    if (p.paymentMethod != PaymentMethod.card) return PaymentResult(p, PaymentOutcome.wrongMethod);
    return PaymentResult(p.copyWith(cardTapped: true), PaymentOutcome.cardApproved);
  }

  PaymentResult giveChange(PaymentSimulation p, int value) {
    if (p.completed) return PaymentResult(p, PaymentOutcome.alreadyComplete);
    if (p.paymentMethod != PaymentMethod.change) return PaymentResult(p, PaymentOutcome.wrongMethod);
    final next = p.copyWith(changeGiven: [...p.changeGiven, value]);
    if (next.changeSelected == next.changeDue) return PaymentResult(next, PaymentOutcome.exact);
    if (next.changeSelected > next.changeDue) return PaymentResult(next, PaymentOutcome.tooMuch);
    return PaymentResult(next, PaymentOutcome.needMore);
  }

  PaymentSimulation takeBackChange(PaymentSimulation p) => p.completed || p.changeGiven.isEmpty
      ? p
      : p.copyWith(changeGiven: p.changeGiven.sublist(0, p.changeGiven.length - 1));

  bool canComplete(PaymentSimulation p) => switch (p.paymentMethod) {
        PaymentMethod.auto => true,
        PaymentMethod.coins || PaymentMethod.notes => p.amountGiven >= p.totalValue,
        PaymentMethod.card => p.cardTapped,
        PaymentMethod.change => p.changeSelected == p.changeDue,
      };

  /// Completes exactly once.
  PaymentResult complete(PaymentSimulation p) {
    if (p.completed) return PaymentResult(p, PaymentOutcome.alreadyComplete);
    if (!canComplete(p)) return PaymentResult(p, PaymentOutcome.notReady);
    return PaymentResult(p.copyWith(completed: true), PaymentOutcome.completed);
  }

  /// "Help me": fills in the exact pieces so maths is never required.
  PaymentSimulation help(PaymentSimulation p) {
    if (p.completed) return p;
    return switch (p.paymentMethod) {
      PaymentMethod.coins => p.copyWith(inserted: breakdown(p.totalValue, coinValues)),
      PaymentMethod.notes => p.copyWith(inserted: breakdown(p.totalValue)),
      PaymentMethod.card => p.copyWith(cardTapped: true),
      PaymentMethod.change => p.copyWith(changeGiven: breakdown(p.changeDue, coinValues)),
      PaymentMethod.auto => p,
    };
  }
}
