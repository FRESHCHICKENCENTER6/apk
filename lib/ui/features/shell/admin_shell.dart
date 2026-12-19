import 'dart:async';
import 'package:flutter/material.dart';

import '../../../core/ist_date.dart';
import '../../core/fcc_theme.dart';
import '../areas/areas_view.dart';
import '../areas/areas_view_model.dart';
import '../catalog/catalog_view.dart';
import '../catalog/catalog_view_model.dart';
import '../orders/orders_view.dart';
import '../orders/orders_view_model.dart';
import '../revenue/revenue_view.dart';
import '../revenue/revenue_view_model.dart';
import '../ring/ring_controller.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    required this.ringController,
    required this.ordersViewModel,
    required this.catalogViewModel,
    required this.areasViewModel,
    required this.revenueViewModel,
  });

  final RingController ringController;
  final OrdersViewModel ordersViewModel;
  final CatalogViewModel catalogViewModel;
  final AreasViewModel areasViewModel;
  final RevenueViewModel revenueViewModel;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tabIndex = 0;
  Timer? _fgPollTimer;

  @override
  void initState() {
    super.initState();
    widget.ringController.init();
    _initialLoad();
    _fgPollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      widget.ordersViewModel.loadOrders(silent: true, reconcilePending: true).then((_) {
        widget.revenueViewModel.syncFromOrders(widget.ordersViewModel.allOrders);
      });
    });
  }

  Future<void> _initialLoad() async {
    await widget.ordersViewModel.loadOrders();
    widget.revenueViewModel.syncFromOrders(widget.ordersViewModel.allOrders);
  }

  @override
  void dispose() {
    _fgPollTimer?.cancel();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? FccTheme.dangerRed : FccTheme.primaryGreen,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _acceptFirstRingingOrder() async {
    final ids = widget.ringController.state.ringingOrderIds.isNotEmpty
        ? widget.ringController.state.ringingOrderIds
        : widget.ordersViewModel.unacceptedPaidOrders.map((o) => o.id).toList();
    if (ids.isEmpty) {
      await widget.ringController.silenceCurrentRing();
      return;
    }
    try {
      for (final id in ids) {
        await widget.ordersViewModel.acceptOrder(id);
        await widget.ringController.notifyOrderAccepted(id);
      }
      widget.revenueViewModel.syncFromOrders(widget.ordersViewModel.allOrders);
      _showSnack(
        ids.length == 1
            ? 'Order accepted -> Preparing Cuts'
            : '${ids.length} orders accepted -> Preparing Cuts',
      );
    } catch (e) {
      _showSnack('Accept failed: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.ringController, widget.ordersViewModel]),
      builder: (context, _) {
        final ringState = widget.ringController.state;
        final unacceptedCount = widget.ordersViewModel.unacceptedPaidOrders.length;
        final badgeCount = unacceptedCount > 0 ? unacceptedCount : widget.ordersViewModel.paidCount;
        final showRingBanner = ringState.isRinging ||
            (ringState.ringEnabled && unacceptedCount > 0 && ringState.ringingOrderIds.isNotEmpty);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'FCC Admin',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                Text(
                  IstDate.formatTodayHeader(),
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Semantics(
                  toggled: ringState.ringEnabled,
                  label: 'Order ring alerts',
                  child: TextButton.icon(
                    onPressed: () => widget.ringController.setRingEnabled(!ringState.ringEnabled),
                    style: TextButton.styleFrom(
                      foregroundColor: ringState.ringEnabled
                          ? const Color(0xFFD9FCE6)
                          : const Color(0xFFE5ECE8),
                      backgroundColor: ringState.ringEnabled
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.white.withValues(alpha: 0.06),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    icon: Icon(
                      ringState.ringEnabled
                          ? Icons.notifications_active
                          : Icons.notifications_off_outlined,
                      size: 18,
                    ),
                    label: Text(
                      ringState.ringEnabled ? 'Ring ON' : 'Ring OFF',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Ring & background settings',
                onPressed: () => _openRingSettingsSheet(context),
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          body: Column(
            children: [
              if (showRingBanner)
                _RingingAlertBanner(
                  summary: ringState.ringingOrderSummary.isNotEmpty
                      ? ringState.ringingOrderSummary
                      : '$unacceptedCount New Paid Order(s) Waiting!',
                  onAccept: _acceptFirstRingingOrder,
                  onSilence: () => widget.ringController.silenceCurrentRing(),
                ),
              if (!ringState.hasNotifPermission ||
                  !ringState.isBatteryIgnored ||
                  !ringState.canUseFullScreenIntent ||
                  ringState.alarmVolumeZero)
                _BackgroundSetupBanner(
                  hasNotif: ringState.hasNotifPermission,
                  batteryIgnored: ringState.isBatteryIgnored,
                  fullScreenAllowed: ringState.canUseFullScreenIntent,
                  alarmVolumeZero: ringState.alarmVolumeZero,
                  onEnableNotif: () => widget.ringController.requestNotificationPermission(),
                  onDisableBatteryOpt: () => widget.ringController.requestBatteryOptimization(),
                  onEnableFullScreen: () => widget.ringController.requestFullScreenIntentPermission(),
                ),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    OrdersView(
                      viewModel: widget.ordersViewModel,
                      ringController: widget.ringController,
                      onOrdersChanged: () =>
                          widget.revenueViewModel.syncFromOrders(widget.ordersViewModel.allOrders),
                      onShowMessage: _showSnack,
                    ),
                    CatalogView(
                      viewModel: widget.catalogViewModel,
                      onShowMessage: _showSnack,
                    ),
                    AreasView(
                      viewModel: widget.areasViewModel,
                      onShowMessage: _showSnack,
                    ),
                    RevenueView(
                      viewModel: widget.revenueViewModel,
                      onDeleteAllOrders: () async {
                        await widget.ordersViewModel.deleteAllOrders();
                        widget.revenueViewModel.syncFromOrders(widget.ordersViewModel.allOrders);
                        await widget.ringController.triggerPollNow();
                        _showSnack('All orders deleted.');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (idx) {
              setState(() => _tabIndex = idx);
              if (idx == 0) {
                widget.ordersViewModel.loadOrders(silent: true);
              } else if (idx == 1) {
                widget.catalogViewModel.loadAll();
              } else if (idx == 2) {
                widget.areasViewModel.loadAreas();
              } else if (idx == 3) {
                widget.revenueViewModel.syncFromOrders(widget.ordersViewModel.allOrders);
              }
            },
            destinations: [
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: badgeCount > 0,
                  label: Text('$badgeCount'),
                  backgroundColor: unacceptedCount > 0 ? FccTheme.dangerRed : FccTheme.gold,
                  child: const Icon(Icons.inventory_2_outlined),
                ),
                label: 'Orders',
              ),
              const NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                label: 'Catalog',
              ),
              const NavigationDestination(
                icon: Icon(Icons.location_on_outlined),
                label: 'Areas',
              ),
              const NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                label: 'Revenue',
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openRingSettingsSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: widget.ringController,
        builder: (sCtx, _) {
          final st = widget.ringController.state;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Order Ring & Background Alerts',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close settings',
                      onPressed: () => Navigator.pop(sCtx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  value: st.ringEnabled,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Order Ring Alert',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    st.ringEnabled
                        ? 'Rings continuously for new paid orders until accepted'
                        : 'Ringtone disabled (silent visual alerts only)',
                  ),
                  onChanged: (v) async {
                    await widget.ringController.setRingEnabled(v);
                    _showSnack(v ? 'Order ring enabled' : 'Order ring disabled');
                  },
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.volume_up_outlined, color: FccTheme.primaryGreen),
                  title: const Text('Test Ringtone (3 sec)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Plays alarm sound & vibration immediately'),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: FccTheme.primaryGreen),
                    onPressed: () {
                      widget.ringController.testRing();
                      _showSnack('Playing 3-second test ringtone');
                    },
                    child: const Text('Test Ring'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.phone_in_talk_outlined, color: FccTheme.primaryGreen),
                  title: const Text('Test Locked-Screen Call (5s)', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Tap, then turn phone screen OFF to test lock-screen ringing'),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: FccTheme.deepForest),
                    onPressed: () async {
                      await widget.ringController.scheduleDelayedTestCall(delaySeconds: 5);
                      if (sCtx.mounted) Navigator.pop(sCtx);
                      _showSnack('Turn phone screen OFF now — call alert will ring in 5s!');
                    },
                    child: const Text('Test 5s'),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    st.isBatteryIgnored ? Icons.verified_user_outlined : Icons.battery_alert,
                    color: st.isBatteryIgnored ? FccTheme.primaryGreen : FccTheme.gold,
                  ),
                  title: const Text('Screen-Off Background Monitoring', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    st.isBatteryIgnored
                        ? 'Battery optimization unrestricted — runs even when screen is off'
                        : 'Tap Allow so Android keeps polling when screen is off or closed',
                  ),
                  trailing: st.isBatteryIgnored
                      ? const Chip(label: Text('Ready'))
                      : OutlinedButton(
                          onPressed: () => widget.ringController.requestBatteryOptimization(),
                          child: const Text('Allow'),
                        ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    st.canUseFullScreenIntent ? Icons.fullscreen : Icons.phonelink_lock_outlined,
                    color: st.canUseFullScreenIntent ? FccTheme.primaryGreen : FccTheme.gold,
                  ),
                  title: const Text('Full-Screen Lock-Screen Call Alert', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    st.canUseFullScreenIntent
                        ? 'Allowed — wakes locked screen like an incoming phone call'
                        : 'Tap Allow on Android 14+ to show incoming order call over lock screen',
                  ),
                  trailing: st.canUseFullScreenIntent
                      ? const Chip(label: Text('Ready'))
                      : OutlinedButton(
                          onPressed: () => widget.ringController.requestFullScreenIntentPermission(),
                          child: const Text('Allow'),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RingingAlertBanner extends StatelessWidget {
  const _RingingAlertBanner({
    required this.summary,
    required this.onAccept,
    required this.onSilence,
  });

  final String summary;
  final VoidCallback onAccept;
  final VoidCallback onSilence;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: FccTheme.dangerRed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.notifications_active, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'NEW PAID ORDER RINGING!',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      summary,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: FccTheme.primaryGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: onAccept,
                child: const Text('Accept', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Silence ring',
                onPressed: onSilence,
                color: Colors.white,
                icon: const Icon(Icons.volume_off),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackgroundSetupBanner extends StatelessWidget {
  const _BackgroundSetupBanner({
    required this.hasNotif,
    required this.batteryIgnored,
    required this.fullScreenAllowed,
    required this.alarmVolumeZero,
    required this.onEnableNotif,
    required this.onDisableBatteryOpt,
    required this.onEnableFullScreen,
  });

  final bool hasNotif;
  final bool batteryIgnored;
  final bool fullScreenAllowed;
  final bool alarmVolumeZero;
  final VoidCallback onEnableNotif;
  final VoidCallback onDisableBatteryOpt;
  final VoidCallback onEnableFullScreen;

  @override
  Widget build(BuildContext context) {
    final msg = alarmVolumeZero && hasNotif && batteryIgnored && fullScreenAllowed
        ? 'Your phone Alarm & Ring volumes are at 0 — turn up volume to hear order calls!'
        : 'Enable permissions so orders ring and wake locked screens like a call:';
    return Container(
      width: double.infinity,
      color: FccTheme.goldBg,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            msg,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: FccTheme.darkText),
          ),
          if (!hasNotif)
            TextButton(
              onPressed: onEnableNotif,
              child: const Text('Allow Notifications'),
            ),
          if (!batteryIgnored)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: FccTheme.gold,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              ),
              onPressed: onDisableBatteryOpt,
              child: const Text('Allow Background'),
            ),
          if (!fullScreenAllowed)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: FccTheme.primaryGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              ),
              onPressed: onEnableFullScreen,
              child: const Text('Allow Lock-Screen Call'),
            ),
        ],
      ),
    );
  }
}
