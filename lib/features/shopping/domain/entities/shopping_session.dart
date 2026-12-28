import '../../../trolley/domain/trolley.dart';
import 'shopping_list.dart';

enum SessionStatus { shopping, readyForCheckout, finished }

class ShoppingSession {
  const ShoppingSession({
    required this.sessionId,
    required this.customerId,
    required this.trolley,
    this.shoppingList,
    this.currentDepartment = 'produce',
    this.status = SessionStatus.shopping,
  });

  final String sessionId;
  final String customerId;

  /// Null in Free Shopping: anything may be picked.
  final ShoppingList? shoppingList;
  final ShoppingTrolley trolley;
  final String currentDepartment;
  final SessionStatus status;

  String get trolleyId => trolley.trolleyId;
  bool get isFreePlay => shoppingList == null;

  bool get canCheckout =>
      isFreePlay ? !trolley.isEmpty : (shoppingList!.isComplete && !trolley.isEmpty);

  ShoppingSession copyWith({
    ShoppingList? list,
    ShoppingTrolley? trolley,
    String? department,
    SessionStatus? status,
  }) =>
      ShoppingSession(
        sessionId: sessionId,
        customerId: customerId,
        shoppingList: list ?? shoppingList,
        trolley: trolley ?? this.trolley,
        currentDepartment: department ?? currentDepartment,
        status: status ?? this.status,
      );

  Map<String, Object?> toJson() => {
        'id': sessionId,
        'cust': customerId,
        'list': shoppingList?.toJson(),
        'trolley': trolley.toJson(),
        'dept': currentDepartment,
        'status': status.name,
      };

  static ShoppingSession fromJson(Map<String, Object?> j) => ShoppingSession(
        sessionId: j['id'].toString(),
        customerId: j['cust'].toString(),
        shoppingList: j['list'] is Map
            ? ShoppingList.fromJson((j['list'] as Map).cast<String, Object?>())
            : null,
        trolley: ShoppingTrolley.fromJson((j['trolley'] as Map).cast<String, Object?>()),
        currentDepartment: j['dept']?.toString() ?? 'produce',
        status: SessionStatus.values.firstWhere((s) => s.name == j['status'],
            orElse: () => SessionStatus.shopping),
      );
}
