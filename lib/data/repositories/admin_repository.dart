import '../../core/config.dart';
import '../../core/ist_date.dart';
import '../models/area_model.dart';
import '../models/banner_model.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';
import '../services/supabase_admin_service.dart';
import 'dart:typed_data';

enum RevenuePeriod { sevenDays, fourteenDays, monthly }

class RevenueBucket {
  const RevenueBucket({
    required this.key,
    required this.shortLabel,
    required this.fullLabel,
    required this.revenue,
    required this.orderCount,
  });

  final String key;
  final String shortLabel;
  final String fullLabel;
  final double revenue;
  final int orderCount;
}

class PaymentModeStat {
  const PaymentModeStat({
    required this.mode,
    required this.revenue,
    required this.count,
  });

  final String mode;
  final double revenue;
  final int count;
}

class TopProductStat {
  const TopProductStat({
    required this.name,
    required this.unit,
    required this.revenue,
    required this.qty,
  });

  final String name;
  final String unit;
  final double revenue;
  final double qty;
}

class RevenueSummary {
  const RevenueSummary({
    required this.paidOrdersCount,
    required this.totalRevenue,
    required this.totalDeliveryFees,
    required this.averageOrderValue,
    required this.todayRevenue,
    required this.todayOrderCount,
    required this.monthRevenue,
    required this.monthOrderCount,
    required this.buckets,
    required this.paymentModes,
    required this.topProducts,
  });

  final int paidOrdersCount;
  final double totalRevenue;
  final double totalDeliveryFees;
  final double averageOrderValue;
  final double todayRevenue;
  final int todayOrderCount;
  final double monthRevenue;
  final int monthOrderCount;
  final List<RevenueBucket> buckets;
  final List<PaymentModeStat> paymentModes;
  final List<TopProductStat> topProducts;

  double get productSales =>
      (totalRevenue - totalDeliveryFees).clamp(0.0, double.infinity);
}

class AdminRepository {
  AdminRepository({required SupabaseAdminService service}) : _service = service;

  final SupabaseAdminService _service;

  Future<List<OrderModel>> getOrders({bool reconcilePending = false}) async {
    final orders = await _service.fetchOrders();
    if (!reconcilePending) return orders;

    final twoHoursAgo = DateTime.now().subtract(const Duration(hours: 2));
    final hasRecentPending = orders.any((o) {
      if (!o.isPendingPayment) return false;
      final dt = DateTime.tryParse(o.createdAt);
      return dt != null && !dt.isBefore(twoHoursAgo);
    });
    if (!hasRecentPending) return orders;

    final newlyPaid = await _service.reconcilePendingPayments(limit: 5);
    if (newlyPaid.isNotEmpty) {
      return _service.fetchOrders();
    }
    return orders;
  }

  Future<void> acceptOrder(String orderId) =>
      _service.updateOrderStatus(orderId, 'preparing');

  Future<void> updateOrderStatus(String orderId, String nextStatus) =>
      _service.updateOrderStatus(orderId, nextStatus);

  Future<void> deleteOrder(String orderId) => _service.deleteOrder(orderId);

  Future<void> deleteAllOrders() => _service.deleteAllOrders();

  Future<List<ProductModel>> getProducts() => _service.fetchProducts();

  Future<void> addProduct({
    required String name,
    required String unit,
    required double price,
  }) =>
      _service.createProduct(name: name, unit: unit, price: price);

  Future<void> editProduct(
    String id, {
    required String name,
    required String unit,
    required double price,
  }) =>
      _service.updateProduct(id, name: name, unit: unit, price: price);

  Future<void> toggleProductActive(ProductModel product) =>
      _service.updateProduct(product.id, active: !product.active);

  Future<void> uploadProductPhoto(
    String productId,
    Uint8List bytes,
    String extension,
    String mimeType,
  ) async {
    final url = await _service.uploadImageToStorage(
      bytes: bytes,
      folder: 'products',
      fileBaseName: 'prod_$productId',
      extension: extension,
      mimeType: mimeType,
    );
    await _service.updateProduct(productId, imageUrl: url);
  }

  Future<void> deleteProduct(String id) => _service.deleteProduct(id);

  Future<List<BannerModel>> getBanners() => _service.fetchBanners();

  Future<void> addBanner({
    required String title,
    required String label,
    required int sortOrder,
  }) =>
      _service.createBanner(title: title, label: label, sortOrder: sortOrder);

  Future<void> toggleBannerActive(BannerModel banner) =>
      _service.updateBanner(banner.id, active: !banner.active);

  Future<void> uploadBannerPhoto(
    String bannerId,
    Uint8List bytes,
    String extension,
    String mimeType,
  ) async {
    final url = await _service.uploadImageToStorage(
      bytes: bytes,
      folder: 'banners',
      fileBaseName: 'ban_$bannerId',
      extension: extension,
      mimeType: mimeType,
    );
    await _service.updateBanner(bannerId, imageUrl: url);
  }

  Future<void> deleteBanner(String id) => _service.deleteBanner(id);

  Future<List<AreaModel>> getAreas() => _service.fetchAreas();

  Future<void> addArea({
    required String name,
    required bool freeDelivery,
    required double deliveryCharge,
  }) =>
      _service.createArea(
        name: name,
        freeDelivery: freeDelivery,
        deliveryCharge: deliveryCharge,
      );

  Future<void> editArea(
    String id, {
    required String name,
    required bool freeDelivery,
    required double deliveryCharge,
  }) =>
      _service.updateArea(
        id,
        name: name,
        freeDelivery: freeDelivery,
        deliveryCharge: deliveryCharge,
      );

  Future<void> makeAreaFree(String id) =>
      _service.updateArea(id, freeDelivery: true, deliveryCharge: 0);

  Future<void> saveOtherAreaCharge({
    AreaModel? existing,
    required bool freeDelivery,
    required double deliveryCharge,
  }) async {
    if (existing != null) {
      await _service.updateArea(
        existing.id,
        name: AppConfig.otherAreaName,
        freeDelivery: freeDelivery,
        deliveryCharge: deliveryCharge,
      );
    } else {
      await _service.createArea(
        name: AppConfig.otherAreaName,
        freeDelivery: freeDelivery,
        deliveryCharge: deliveryCharge,
      );
    }
  }

  Future<void> deleteArea(String id) => _service.deleteArea(id);

  RevenueSummary buildRevenueSummary(
    List<OrderModel> allOrders,
    RevenuePeriod period, {
    DateTime? nowIstOverride,
  }) {
    final paid = allOrders.where((o) => o.isPaid).toList();
    final totalRev = paid.fold<double>(0.0, (s, o) => s + o.totalAmount);
    final totalDeliv = paid.fold<double>(0.0, (s, o) => s + o.deliveryCharge);
    final aov = paid.isEmpty ? 0.0 : totalRev / paid.length;

    final nowIst = nowIstOverride ?? IstDate.nowIst();
    final todayKey = IstDate.toDateKeyFromDate(nowIst);
    final monthKey = todayKey.substring(0, 7);

    var todayRev = 0.0;
    var todayCnt = 0;
    var monthRev = 0.0;
    var monthCnt = 0;

    for (final o in paid) {
      final ts = o.paidAt.isNotEmpty ? o.paidAt : o.createdAt;
      if (IstDate.toDateKey(ts) == todayKey) {
        todayRev += o.totalAmount;
        todayCnt++;
      }
      if (IstDate.toMonthKey(ts) == monthKey) {
        monthRev += o.totalAmount;
        monthCnt++;
      }
    }

    final buckets = _computeBuckets(paid, period, nowIst);
    final modeMap = <String, ({double rev, int cnt})>{};
    for (final o in paid) {
      final m = o.normalizedPaymentMode;
      final prev = modeMap[m];
      modeMap[m] = (
        rev: (prev?.rev ?? 0.0) + o.totalAmount,
        cnt: (prev?.cnt ?? 0) + 1,
      );
    }
    final modes = modeMap.entries
        .map((e) => PaymentModeStat(mode: e.key, revenue: e.value.rev, count: e.value.cnt))
        .toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));

    final prodMap = <String, ({double rev, double qty, String unit})>{};
    for (final o in paid) {
      for (final it in o.items) {
        final prev = prodMap[it.name];
        prodMap[it.name] = (
          rev: (prev?.rev ?? 0.0) + it.lineTotal,
          qty: (prev?.qty ?? 0.0) + it.qty,
          unit: it.unit,
        );
      }
    }
    final topProds = prodMap.entries
        .map(
          (e) => TopProductStat(
            name: e.key,
            unit: e.value.unit,
            revenue: e.value.rev,
            qty: e.value.qty,
          ),
        )
        .toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));

    return RevenueSummary(
      paidOrdersCount: paid.length,
      totalRevenue: totalRev,
      totalDeliveryFees: totalDeliv,
      averageOrderValue: aov,
      todayRevenue: todayRev,
      todayOrderCount: todayCnt,
      monthRevenue: monthRev,
      monthOrderCount: monthCnt,
      buckets: buckets,
      paymentModes: modes,
      topProducts: topProds.take(5).toList(),
    );
  }

  List<RevenueBucket> _computeBuckets(
    List<OrderModel> paid,
    RevenuePeriod period,
    DateTime nowIst,
  ) {
    if (period == RevenuePeriod.monthly) {
      final monthly = <String, ({double rev, int cnt})>{};
      for (final o in paid) {
        final m = IstDate.toMonthKey(o.paidAt.isNotEmpty ? o.paidAt : o.createdAt);
        if (m.isEmpty) continue;
        final prev = monthly[m];
        monthly[m] = (
          rev: (prev?.rev ?? 0.0) + o.totalAmount,
          cnt: (prev?.cnt ?? 0) + 1,
        );
      }
      final keys = monthly.keys.toList()..sort();
      return keys
          .map(
            (m) => RevenueBucket(
              key: m,
              shortLabel: IstDate.shortMonthLabel(m),
              fullLabel: IstDate.fullMonthLabel(m),
              revenue: monthly[m]!.rev,
              orderCount: monthly[m]!.cnt,
            ),
          )
          .toList();
    }

    final days = period == RevenuePeriod.fourteenDays ? 14 : 7;
    final daily = <String, ({double rev, int cnt})>{};
    for (var i = days - 1; i >= 0; i--) {
      final d = nowIst.subtract(Duration(days: i));
      daily[IstDate.toDateKeyFromDate(d)] = (rev: 0.0, cnt: 0);
    }
    for (final o in paid) {
      final k = IstDate.toDateKey(o.paidAt.isNotEmpty ? o.paidAt : o.createdAt);
      final prev = daily[k];
      if (prev != null) {
        daily[k] = (rev: prev.rev + o.totalAmount, cnt: prev.cnt + 1);
      }
    }
    return daily.entries
        .map(
          (e) => RevenueBucket(
            key: e.key,
            shortLabel: IstDate.shortDayLabel(e.key),
            fullLabel: IstDate.fullDayLabel(e.key),
            revenue: e.value.rev,
            orderCount: e.value.cnt,
          ),
        )
        .toList();
  }
}
