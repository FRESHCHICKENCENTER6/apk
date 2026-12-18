import 'dart:convert';

import 'package:fcc_admin_app/data/models/area_model.dart';
import 'package:fcc_admin_app/data/models/order_model.dart';
import 'package:fcc_admin_app/data/repositories/admin_repository.dart';
import 'package:fcc_admin_app/data/services/supabase_admin_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('OrderModel & AreaModel', () {
    test('identifies paid new order vs accepted preparing order', () {
      final newPaid = OrderModel.fromJson({
        'id': 'o1',
        'customer_name': 'Imran',
        'phone': '9823471652',
        'total_amount': 320,
        'payment_status': 'PAID',
        'order_status': 'new',
        'merchant_order_id': 'FCC_1',
        'items': [
          {'name': 'Curry Cut', 'qty': 1, 'unit': 'kg', 'line_total': 240},
        ],
      });
      expect(newPaid.isPaid, isTrue);
      expect(newPaid.isUnacceptedNew, isTrue);
      expect(newPaid.itemsSummary, 'Curry Cut (1kg)');

      final accepted = newPaid.copyWith(orderStatus: 'preparing');
      expect(accepted.isUnacceptedNew, isFalse);
      expect(accepted.orderStatus, 'preparing');
    });

    test('computes Other Area and custom locality charges cleanly', () {
      final other = AreaModel.fromJson({
        'id': 'a_other',
        'name': 'Other (Solapur City)',
        'free_delivery': false,
        'delivery_charge': 75,
      });
      expect(other.isOtherArea, isTrue);
      expect(other.effectiveDeliveryCharge, 75.0);
      expect(other.isEffectivelyFree, isFalse);

      final freeArea = AreaModel.fromJson({
        'id': 'a1',
        'name': 'Shaniwar Peth',
        'free_delivery': true,
        'delivery_charge': 0,
      });
      expect(freeArea.isOtherArea, isFalse);
      expect(freeArea.isEffectivelyFree, isTrue);
    });
  });

  group('AdminRepository', () {
    test('acceptOrder patches order_status to preparing', () async {
      String? capturedMethod;
      String? capturedPath;
      Map<String, dynamic>? capturedBody;

      final mockClient = MockClient((request) async {
        capturedMethod = request.method;
        capturedPath = request.url.toString();
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('', 204);
      });

      final repo = AdminRepository(service: SupabaseAdminService(client: mockClient));
      await repo.acceptOrder('ord-123');

      expect(capturedMethod, 'PATCH');
      expect(capturedPath, contains('/rest/v1/orders?id=eq.ord-123'));
      expect(capturedBody, {'order_status': 'preparing'});
    });

    test('buildRevenueSummary computes IST totals, payment modes, and top cuts', () {
      final repo = AdminRepository(service: SupabaseAdminService(client: MockClient((_) async => http.Response('[]', 200))));
      final orders = [
        OrderModel.fromJson({
          'id': 'o1',
          'payment_status': 'PAID',
          'order_status': 'preparing',
          'payment_mode': 'UPI_QR',
          'total_amount': 500,
          'delivery_charge': 50,
          'created_at': '2026-12-18T10:00:00Z',
          'items': [
            {'name': 'Boneless', 'qty': 1.5, 'unit': 'kg', 'line_total': 450},
          ],
        }),
        OrderModel.fromJson({
          'id': 'o2',
          'payment_status': 'PENDING',
          'merchant_order_id': 'FCC_P2',
          'total_amount': 240,
          'created_at': '2026-12-18T11:00:00Z',
        }),
      ];

      final summary = repo.buildRevenueSummary(
        orders,
        RevenuePeriod.sevenDays,
        nowIstOverride: DateTime(2026, 12, 18, 16, 0),
      );

      expect(summary.paidOrdersCount, 1);
      expect(summary.totalRevenue, 500.0);
      expect(summary.productSales, 450.0);
      expect(summary.totalDeliveryFees, 50.0);
      expect(summary.todayOrderCount, 1);
      expect(summary.paymentModes.first.mode, 'UPI_QR');
      expect(summary.topProducts.first.name, 'Boneless');
    });
  });
}
