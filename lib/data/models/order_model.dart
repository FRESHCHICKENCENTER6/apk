class OrderItemModel {
  const OrderItemModel({
    required this.name,
    required this.qty,
    required this.unit,
    required this.price,
    required this.lineTotal,
  });

  final String name;
  final double qty;
  final String unit;
  final double price;
  final double lineTotal;

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    final qty = _toDouble(json['qty'], fallback: 1.0);
    final price = _toDouble(json['price'], fallback: 0.0);
    final rawLine = json['line_total'];
    final line = rawLine != null ? _toDouble(rawLine) : qty * price;
    return OrderItemModel(
      name: (json['name']?.toString().trim().isNotEmpty ?? false)
          ? json['name'].toString().trim()
          : 'Item',
      qty: qty,
      unit: json['unit']?.toString().trim() ?? 'kg',
      price: price,
      lineTotal: line,
    );
  }

  String get qtyFormatted {
    if (qty % 1 == 0) return qty.toInt().toString();
    return qty.toStringAsFixed(1);
  }
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.area,
    required this.estimatedDelivery,
    required this.items,
    required this.deliveryCharge,
    required this.totalAmount,
    required this.paymentStatus,
    required this.orderStatus,
    required this.merchantOrderId,
    required this.phonepeTransactionId,
    required this.utr,
    required this.paymentMode,
    required this.notes,
    required this.paidAt,
    required this.createdAt,
  });

  final String id;
  final String customerName;
  final String phone;
  final String address;
  final String area;
  final String estimatedDelivery;
  final List<OrderItemModel> items;
  final double deliveryCharge;
  final double totalAmount;
  final String paymentStatus;
  final String orderStatus;
  final String merchantOrderId;
  final String phonepeTransactionId;
  final String utr;
  final String paymentMode;
  final String notes;
  final String paidAt;
  final String createdAt;

  static const List<String> allStatuses = [
    'new',
    'preparing',
    'out_for_delivery',
    'delivered',
    'cancelled',
    'pending_payment',
    'payment_failed',
  ];

  bool get isPaid {
    final st = paymentStatus.toUpperCase();
    if (st == 'PAID') return true;
    if (st.isEmpty && merchantOrderId.isEmpty) return true;
    return false;
  }

  bool get isPendingPayment => paymentStatus.toUpperCase() == 'PENDING' && merchantOrderId.isNotEmpty;

  bool get isFailedPayment => paymentStatus.toUpperCase() == 'FAILED';

  bool get isUnacceptedNew {
    if (!isPaid) return false;
    final st = orderStatus.trim().toLowerCase();
    return st.isEmpty || st == 'new';
  }

  String get normalizedPaymentMode {
    if (paymentMode.trim().isNotEmpty) return paymentMode.trim().toUpperCase();
    return merchantOrderId.isNotEmpty ? 'PHONEPE' : 'LEGACY';
  }

  String get itemsSummary =>
      items.map((it) => '${it.name} (${it.qtyFormatted}${it.unit})').join(', ');

  OrderModel copyWith({String? orderStatus}) {
    return OrderModel(
      id: id,
      customerName: customerName,
      phone: phone,
      address: address,
      area: area,
      estimatedDelivery: estimatedDelivery,
      items: items,
      deliveryCharge: deliveryCharge,
      totalAmount: totalAmount,
      paymentStatus: paymentStatus,
      orderStatus: orderStatus ?? this.orderStatus,
      merchantOrderId: merchantOrderId,
      phonepeTransactionId: phonepeTransactionId,
      utr: utr,
      paymentMode: paymentMode,
      notes: notes,
      paidAt: paidAt,
      createdAt: createdAt,
    );
  }

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final parsedItems = <OrderItemModel>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map<String, dynamic>) {
          parsedItems.add(OrderItemModel.fromJson(entry));
        } else if (entry is Map) {
          parsedItems.add(OrderItemModel.fromJson(Map<String, dynamic>.from(entry)));
        }
      }
    }

    return OrderModel(
      id: (json['id'] ?? '').toString(),
      customerName: (json['customer_name'] ?? '').toString().trim(),
      phone: (json['phone'] ?? '').toString().trim(),
      address: (json['address'] ?? '').toString().trim(),
      area: (json['area'] ?? '').toString().trim(),
      estimatedDelivery: (json['estimated_delivery'] ?? '').toString().trim(),
      items: parsedItems,
      deliveryCharge: _toDouble(json['delivery_charge']),
      totalAmount: _toDouble(json['total_amount']),
      paymentStatus: (json['payment_status'] ?? '').toString().trim(),
      orderStatus: (json['order_status'] ?? 'new').toString().trim().isEmpty
          ? 'new'
          : json['order_status'].toString().trim(),
      merchantOrderId: (json['merchant_order_id'] ?? '').toString().trim(),
      phonepeTransactionId: (json['phonepe_transaction_id'] ?? '').toString().trim(),
      utr: (json['utr'] ?? '').toString().trim(),
      paymentMode: (json['payment_mode'] ?? '').toString().trim(),
      notes: (json['notes'] ?? '').toString().trim(),
      paidAt: (json['paid_at'] ?? '').toString().trim(),
      createdAt: (json['created_at'] ?? '').toString().trim(),
    );
  }
}

double _toDouble(Object? val, {double fallback = 0.0}) {
  if (val == null) return fallback;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString().trim()) ?? fallback;
}
