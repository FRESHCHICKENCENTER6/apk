import 'dart:async';
import 'dart:convert';

import 'package:fcc_admin_app/data/models/ring_state.dart';
import 'package:fcc_admin_app/data/repositories/admin_repository.dart';
import 'package:fcc_admin_app/data/services/ring_bridge_service.dart';
import 'package:fcc_admin_app/data/services/supabase_admin_service.dart';
import 'package:fcc_admin_app/ui/core/fcc_theme.dart';
import 'package:fcc_admin_app/ui/features/areas/areas_view_model.dart';
import 'package:fcc_admin_app/ui/features/catalog/catalog_view_model.dart';
import 'package:fcc_admin_app/ui/features/orders/orders_view_model.dart';
import 'package:fcc_admin_app/ui/features/revenue/revenue_view_model.dart';
import 'package:fcc_admin_app/ui/features/ring/ring_controller.dart';
import 'package:fcc_admin_app/ui/features/shell/admin_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeRingBridgeService implements RingBridgeService {
  final StreamController<RingMonitorState> _controller =
      StreamController<RingMonitorState>.broadcast();

  RingMonitorState current = const RingMonitorState(
    serviceRunning: true,
    ringEnabled: true,
    isRinging: true,
    ringingOrderIds: ['ord-1'],
    ringingOrderSummary: 'Rahul · ₹290 · Shaniwar Peth',
    unacceptedOrderIds: ['ord-1'],
    hasNotifPermission: true,
    isBatteryIgnored: true,
  );

  final List<String> acceptedNotifiedIds = [];
  bool testRingCalled = false;

  @override
  Stream<RingMonitorState> get stateStream => _controller.stream;

  @override
  Future<RingMonitorState> getState() async => current;

  @override
  Future<RingMonitorState> setRingEnabled(bool enabled) async {
    current = current.copyWith(
      ringEnabled: enabled,
      isRinging: enabled && current.ringingOrderIds.isNotEmpty,
    );
    _controller.add(current);
    return current;
  }

  @override
  Future<void> silenceCurrentRing(List<String> orderIds) async {
    current = current.copyWith(isRinging: false, ringingOrderIds: const [], ringingOrderSummary: '');
    _controller.add(current);
  }

  @override
  Future<void> notifyOrderAccepted(String orderId) async {
    acceptedNotifiedIds.add(orderId);
    final remaining = current.unacceptedOrderIds.where((id) => id != orderId).toList();
    current = current.copyWith(
      isRinging: remaining.isNotEmpty && current.ringEnabled,
      ringingOrderIds: remaining,
      ringingOrderSummary: '',
      unacceptedOrderIds: remaining,
    );
    _controller.add(current);
  }

  @override
  Future<void> testRing() async {
    testRingCalled = true;
  }

  @override
  Future<void> scheduleDelayedTestCall({int delaySeconds = 5}) async {}

  @override
  Future<void> triggerPollNow() async {}

  @override
  Future<void> requestBatteryOptimization() async {}

  @override
  Future<void> requestFullScreenIntentPermission() async {}

  @override
  Future<bool> requestNotificationPermission() async => true;

  void dispose() => _controller.close();
}

void main() {
  testWidgets('AdminShell shows ringing banner, accepts order to preparing, and toggles Ring ON/OFF',
      (WidgetTester tester) async {
    var orderStatus = 'new';

    final mockClient = MockClient((request) async {
      final url = request.url.toString();
      if (request.method == 'PATCH' && url.contains('/orders?id=eq.ord-1')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        orderStatus = body['order_status'] as String;
        return http.Response('', 204);
      }
      if (url.contains('/orders')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'ord-1',
              'customer_name': 'Rahul',
              'phone': '9823471652',
              'address': '66 Shaniwar Peth',
              'area': 'Shaniwar Peth',
              'total_amount': 290,
              'delivery_charge': 0,
              'payment_status': 'PAID',
              'order_status': orderStatus,
              'merchant_order_id': 'FCC_TEST_1',
              'created_at': '2026-12-18T12:00:00Z',
              'items': [
                {'name': 'Curry Cut', 'qty': 1, 'unit': 'kg', 'line_total': 290},
              ],
            }
          ]),
          200,
        );
      }
      if (url.contains('/products')) {
        return http.Response(
          jsonEncode([
            {'id': 'p1', 'name': 'Curry Cut', 'unit': 'kg', 'price': 240, 'active': true},
          ]),
          200,
        );
      }
      if (url.contains('/banners')) {
        return http.Response('[]', 200);
      }
      if (url.contains('/areas')) {
        return http.Response(
          jsonEncode([
            {'id': 'a_other', 'name': 'Other (Solapur City)', 'free_delivery': false, 'delivery_charge': 60},
          ]),
          200,
        );
      }
      return http.Response('[]', 200);
    });

    final repo = AdminRepository(service: SupabaseAdminService(client: mockClient));
    final fakeBridge = FakeRingBridgeService();
    final ordersVm = OrdersViewModel(repository: repo);
    final catalogVm = CatalogViewModel(repository: repo);
    final areasVm = AreasViewModel(repository: repo);
    final revenueVm = RevenueViewModel(repository: repo);
    final ringController = RingController(bridge: fakeBridge);

    await tester.pumpWidget(
      MaterialApp(
        theme: FccTheme.buildLightTheme(),
        home: AdminShell(
          ringController: ringController,
          ordersViewModel: ordersVm,
          catalogViewModel: catalogVm,
          areasViewModel: areasVm,
          revenueViewModel: revenueVm,
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('NEW PAID ORDER RINGING!'), findsOneWidget);
    expect(find.text('Accept Order'), findsOneWidget);
    expect(find.text('Ring ON'), findsOneWidget);

    final a11yHandle = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    a11yHandle.dispose();

    // Accept the ringing order -> patches status to 'preparing' & stops ringing banner
    await tester.ensureVisible(find.text('Accept Order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accept Order'));
    await tester.pumpAndSettle();

    expect(orderStatus, 'preparing');
    expect(fakeBridge.acceptedNotifiedIds, ['ord-1']);
    expect(find.text('NEW PAID ORDER RINGING!'), findsNothing);
    expect(find.text('Accept Order'), findsNothing);
    expect(find.text('PREPARING'), findsOneWidget);

    // Toggle Ring OFF in AppBar
    await tester.tap(find.text('Ring ON'));
    await tester.pumpAndSettle();
    expect(fakeBridge.current.ringEnabled, isFalse);
    expect(find.text('Ring OFF'), findsOneWidget);

    // Verify all other tabs render cleanly
    await tester.tap(find.text('Catalog'));
    await tester.pumpAndSettle();
    expect(find.text('Add New Chicken Cut'), findsOneWidget);

    await tester.tap(find.text('Areas'));
    await tester.pumpAndSettle();
    expect(find.text('Other (Solapur City) Delivery Charge'), findsOneWidget);

    await tester.tap(find.text('Revenue'));
    await tester.pumpAndSettle();
    expect(find.text('TOTAL CONFIRMED REVENUE'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    fakeBridge.dispose();
    ringController.dispose();
    ordersVm.dispose();
    catalogVm.dispose();
    areasVm.dispose();
    revenueVm.dispose();
  });
}
