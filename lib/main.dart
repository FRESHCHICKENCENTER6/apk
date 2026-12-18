import 'package:flutter/material.dart';

import 'data/repositories/admin_repository.dart';
import 'data/services/ring_bridge_service.dart';
import 'data/services/supabase_admin_service.dart';
import 'ui/core/fcc_theme.dart';
import 'ui/features/areas/areas_view_model.dart';
import 'ui/features/catalog/catalog_view_model.dart';
import 'ui/features/orders/orders_view_model.dart';
import 'ui/features/revenue/revenue_view_model.dart';
import 'ui/features/ring/ring_controller.dart';
import 'ui/features/shell/admin_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FccAdminApp());
}

class FccAdminApp extends StatefulWidget {
  const FccAdminApp({super.key});

  @override
  State<FccAdminApp> createState() => _FccAdminAppState();
}

class _FccAdminAppState extends State<FccAdminApp> {
  late final SupabaseAdminService _apiService;
  late final AdminRepository _repository;
  late final AndroidRingBridgeService _ringBridge;
  late final OrdersViewModel _ordersVm;
  late final CatalogViewModel _catalogVm;
  late final AreasViewModel _areasVm;
  late final RevenueViewModel _revenueVm;
  late final RingController _ringController;

  @override
  void initState() {
    super.initState();
    _apiService = SupabaseAdminService();
    _repository = AdminRepository(service: _apiService);
    _ringBridge = AndroidRingBridgeService();
    _ordersVm = OrdersViewModel(repository: _repository);
    _catalogVm = CatalogViewModel(repository: _repository);
    _areasVm = AreasViewModel(repository: _repository);
    _revenueVm = RevenueViewModel(repository: _repository);
    _ringController = RingController(
      bridge: _ringBridge,
      onMonitorTick: () {
        _ordersVm.loadOrders(silent: true, reconcilePending: false).then((_) {
          _revenueVm.syncFromOrders(_ordersVm.allOrders);
        });
      },
    );
  }

  @override
  void dispose() {
    _ringController.dispose();
    _ordersVm.dispose();
    _catalogVm.dispose();
    _areasVm.dispose();
    _revenueVm.dispose();
    _apiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FCC Admin',
      debugShowCheckedModeBanner: false,
      theme: FccTheme.buildLightTheme(),
      home: AdminShell(
        ringController: _ringController,
        ordersViewModel: _ordersVm,
        catalogViewModel: _catalogVm,
        areasViewModel: _areasVm,
        revenueViewModel: _revenueVm,
      ),
    );
  }
}
