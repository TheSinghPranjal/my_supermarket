import 'entities/customer.dart';

/// Cast lookup and customer lifecycle helpers. Customers are always patient:
/// satisfaction only goes up.
class CustomerManager {
  CustomerManager(List<Customer> customers)
      : customers = List.unmodifiable(customers),
        _byId = {for (final c in customers) c.customerId: c};

  final List<Customer> customers;
  final Map<String, Customer> _byId;

  Customer operator [](String id) => _byId[id] ?? customers.first;
  bool exists(String id) => _byId.containsKey(id);

  /// Shoppers available in Free Shopping (staff excluded).
  List<Customer> get shoppers => customers.where((c) => c.familyId != 'staff').toList();

  int raiseSatisfaction(int current, [int by = 5]) => (current + by).clamp(0, 100);

  String greeting(String id) => 'Hello! I\'m ${this[id].name.split(' ').first}.';
}
