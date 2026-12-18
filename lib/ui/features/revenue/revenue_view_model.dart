import 'package:flutter/foundation.dart';

import '../../../data/models/order_model.dart';
import '../../../data/repositories/admin_repository.dart';

class RevenueViewModel extends ChangeNotifier {
  RevenueViewModel({required AdminRepository repository})
      : _repository = repository;

  final AdminRepository _repository;

  RevenuePeriod _period = RevenuePeriod.sevenDays;
  RevenuePeriod get period => _period;

  int? _selectedBucketIdx;
  int? get selectedBucketIdx => _selectedBucketIdx;

  List<OrderModel> _orders = const [];
  RevenueSummary? _summary;
  RevenueSummary? get summary => _summary;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  void syncFromOrders(List<OrderModel> orders) {
    _orders = orders;
    _rebuildSummary();
  }

  Future<void> loadRevenue() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _orders = await _repository.getOrders();
      _rebuildSummary();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setPeriod(RevenuePeriod next) {
    if (_period == next) return;
    _period = next;
    _selectedBucketIdx = null;
    _rebuildSummary();
  }

  void selectBucket(int idx) {
    _selectedBucketIdx = idx;
    notifyListeners();
  }

  void _rebuildSummary() {
    final s = _repository.buildRevenueSummary(_orders, _period);
    _summary = s;
    if (_selectedBucketIdx == null || _selectedBucketIdx! >= s.buckets.length) {
      final lastNonZero = s.buckets.lastIndexWhere((b) => b.revenue > 0);
      _selectedBucketIdx =
          lastNonZero >= 0 ? lastNonZero : (s.buckets.isEmpty ? null : s.buckets.length - 1);
    }
    notifyListeners();
  }
}
