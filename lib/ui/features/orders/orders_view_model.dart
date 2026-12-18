import 'package:flutter/foundation.dart';

import '../../../core/ist_date.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/admin_repository.dart';

enum OrderPaymentFilter { all, paid, pending, failed }

class OrdersViewModel extends ChangeNotifier {
  OrdersViewModel({required AdminRepository repository})
      : _repository = repository;

  final AdminRepository _repository;

  List<OrderModel> _orders = const [];
  List<OrderModel> get allOrders => _orders;

  OrderPaymentFilter _filter = OrderPaymentFilter.all;
  OrderPaymentFilter get filter => _filter;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  final Set<String> _busyIds = <String>{};
  bool isBusy(String id) => _busyIds.contains(id);

  List<OrderModel> get filteredOrders {
    switch (_filter) {
      case OrderPaymentFilter.all:
        return _orders;
      case OrderPaymentFilter.paid:
        return _orders.where((o) => o.isPaid).toList();
      case OrderPaymentFilter.pending:
        return _orders.where((o) => o.isPendingPayment).toList();
      case OrderPaymentFilter.failed:
        return _orders.where((o) => o.isFailedPayment).toList();
    }
  }

  List<OrderModel> get paidOrders => _orders.where((o) => o.isPaid).toList();

  List<OrderModel> get unacceptedPaidOrders =>
      _orders.where((o) => o.isUnacceptedNew).toList();

  int get paidCount => paidOrders.length;
  int get unpaidCount => _orders.length - paidCount;

  int get todayPaidCount {
    final todayKey = IstDate.toDateKeyFromDate(IstDate.nowIst());
    return paidOrders.where((o) => IstDate.toDateKey(o.createdAt) == todayKey).length;
  }

  double get totalPaidRevenue =>
      paidOrders.fold<double>(0.0, (sum, o) => sum + o.totalAmount);

  void setFilter(OrderPaymentFilter next) {
    if (_filter == next) return;
    _filter = next;
    notifyListeners();
  }

  Future<void> loadOrders({bool silent = false, bool reconcilePending = true}) async {
    if (!silent) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }
    try {
      _orders = await _repository.getOrders(reconcilePending: reconcilePending);
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> acceptOrder(String orderId) async {
    await updateOrderStatus(orderId, 'preparing');
  }

  Future<void> updateOrderStatus(String orderId, String nextStatus) async {
    _busyIds.add(orderId);
    notifyListeners();
    try {
      await _repository.updateOrderStatus(orderId, nextStatus);
      _orders = _orders
          .map((o) => o.id == orderId ? o.copyWith(orderStatus: nextStatus) : o)
          .toList();
    } finally {
      _busyIds.remove(orderId);
      notifyListeners();
    }
  }

  Future<void> deleteOrder(String orderId) async {
    _busyIds.add(orderId);
    notifyListeners();
    try {
      await _repository.deleteOrder(orderId);
      _orders = _orders.where((o) => o.id != orderId).toList();
    } finally {
      _busyIds.remove(orderId);
      notifyListeners();
    }
  }

  Future<void> deleteAllOrders() async {
    _isLoading = true;
    notifyListeners();
    try {
      await _repository.deleteAllOrders();
      _orders = const [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
