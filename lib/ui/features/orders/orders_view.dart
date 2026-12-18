import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ist_date.dart';
import '../../../data/models/order_model.dart';
import '../../core/fcc_theme.dart';
import '../ring/ring_controller.dart';
import 'orders_view_model.dart';

class OrdersView extends StatelessWidget {
  const OrdersView({
    super.key,
    required this.viewModel,
    required this.ringController,
    required this.onOrdersChanged,
    required this.onShowMessage,
  });

  final OrdersViewModel viewModel;
  final RingController ringController;
  final VoidCallback onOrdersChanged;
  final void Function(String message, {bool isError}) onShowMessage;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final orders = viewModel.filteredOrders;
        return RefreshIndicator(
          color: FccTheme.primaryGreen,
          onRefresh: () async {
            await ringController.triggerPollNow();
            await viewModel.loadOrders(silent: true);
            onOrdersChanged();
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
            children: [
              _StatsGrid(viewModel: viewModel),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Orders (${orders.length})',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: FccTheme.darkText,
                                ),
                              ),
                              if (viewModel.unacceptedPaidOrders.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: FccTheme.dangerBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${viewModel.unacceptedPaidOrders.length} NEW',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: FccTheme.dangerRed,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await ringController.triggerPollNow();
                                  await viewModel.loadOrders();
                                  onOrdersChanged();
                                },
                                icon: const Icon(Icons.refresh, size: 17),
                                label: const Text('Refresh'),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: 'Delete all orders',
                                onPressed: () => _confirmDeleteAll(context),
                                color: FccTheme.dangerRed,
                                icon: const Icon(Icons.delete_sweep_outlined),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip('All', OrderPaymentFilter.all),
                            const SizedBox(width: 6),
                            _filterChip('Paid Only', OrderPaymentFilter.paid),
                            const SizedBox(width: 6),
                            _filterChip('Pending', OrderPaymentFilter.pending),
                            const SizedBox(width: 6),
                            _filterChip('Failed', OrderPaymentFilter.failed),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (viewModel.isLoading && orders.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (viewModel.error != null && orders.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(
                          'Failed to load orders: ${viewModel.error}',
                          style: const TextStyle(color: FccTheme.dangerRed),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () => viewModel.loadOrders(),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (orders.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(
                      child: Text(
                        'No orders matching filter.',
                        style: TextStyle(color: FccTheme.mutedGray, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                )
              else
                ...List.generate(orders.length, (i) {
                  final o = orders[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OrderCard(
                      order: o,
                      displayIndex: orders.length - i,
                      busy: viewModel.isBusy(o.id),
                      onAccept: () => _handleAccept(o),
                      onView: () => _openOrderDetails(context, o),
                      onCall: () => _callCustomer(o.phone),
                      onWhatsApp: () => _openWhatsApp(o),
                      onDelete: () => _confirmDeleteSingle(context, o),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Widget _filterChip(String label, OrderPaymentFilter target) {
    final selected = viewModel.filter == target;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: FccTheme.greenPale,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w700,
        color: selected ? FccTheme.primaryGreen : FccTheme.mutedGray,
      ),
      onSelected: (_) => viewModel.setFilter(target),
    );
  }

  Future<void> _handleAccept(OrderModel o) async {
    try {
      await viewModel.acceptOrder(o.id);
      await ringController.notifyOrderAccepted(o.id);
      onOrdersChanged();
      onShowMessage('Order accepted (${o.customerName}) -> Preparing Cuts');
    } catch (e) {
      onShowMessage('Failed to accept order: $e', isError: true);
    }
  }

  Future<void> _confirmDeleteSingle(BuildContext context, OrderModel o) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Order'),
        content: Text('Delete order from ${o.customerName.isEmpty ? "Customer" : o.customerName}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: FccTheme.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await viewModel.deleteOrder(o.id);
      await ringController.notifyOrderAccepted(o.id);
      onOrdersChanged();
      onShowMessage('Order deleted.');
    } catch (e) {
      onShowMessage('Delete failed: $e', isError: true);
    }
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete ALL Orders?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('This permanently deletes all order and payment records. Type DELETE ALL to confirm:'),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Confirmation Text',
                hintText: 'DELETE ALL',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: FccTheme.dangerRed),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim() == 'DELETE ALL'),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (confirmed != true) return;
    try {
      await viewModel.deleteAllOrders();
      await ringController.triggerPollNow();
      onOrdersChanged();
      onShowMessage('All orders deleted.');
    } catch (e) {
      onShowMessage('Delete all failed: $e', isError: true);
    }
  }

  Future<void> _openOrderDetails(BuildContext context, OrderModel order) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        var currentStatus = OrderModel.allStatuses.contains(order.orderStatus)
            ? order.orderStatus
            : 'new';
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.receipt_long, color: FccTheme.primaryGreen),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Order Details',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close order details',
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),
                _detailRow('Customer', order.customerName.isEmpty ? '—' : order.customerName),
                _detailRow('Phone', order.phone.isEmpty ? '—' : order.phone),
                _detailRow('Address', order.address.isEmpty ? '—' : order.address),
                if (order.area.isNotEmpty) _detailRow('Area', order.area),
                _detailRow('Delivery Slot', order.estimatedDelivery.isEmpty ? '—' : order.estimatedDelivery),
                _detailRow('Payment', order.isPaid ? 'PAID · ${order.normalizedPaymentMode}' : order.paymentStatus),
                if (order.merchantOrderId.isNotEmpty) _detailRow('Order Ref', order.merchantOrderId),
                if (order.phonepeTransactionId.isNotEmpty) _detailRow('Txn ID', order.phonepeTransactionId),
                if (order.utr.isNotEmpty) _detailRow('UPI UTR', order.utr),
                _detailRow(
                  'Delivery Fee',
                  order.deliveryCharge > 0 ? IstDate.formatRupees(order.deliveryCharge) : 'FREE',
                ),
                _detailRow('Total', IstDate.formatRupees(order.totalAmount), boldValue: true),
                _detailRow('Date (IST)', IstDate.formatDateTime(order.createdAt)),
                if (order.notes.isNotEmpty) _detailRow('Notes', order.notes),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: currentStatus,
                  decoration: const InputDecoration(labelText: 'Order Status'),
                  items: OrderModel.allStatuses
                      .map(
                        (st) => DropdownMenuItem<String>(
                          value: st,
                          child: Text(st.replaceAll('_', ' ').toUpperCase()),
                        ),
                      )
                      .toList(),
                  onChanged: (next) async {
                    if (next == null || next == currentStatus) return;
                    setSheetState(() => currentStatus = next);
                    try {
                      await viewModel.updateOrderStatus(order.id, next);
                      if (next != 'new') {
                        await ringController.notifyOrderAccepted(order.id);
                      }
                      onOrdersChanged();
                      onShowMessage('Order status updated to ${next.toUpperCase()}');
                    } catch (e) {
                      onShowMessage('Status update failed: $e', isError: true);
                    }
                  },
                ),
                const SizedBox(height: 16),
                const Text(
                  'ITEMS ORDERED',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: FccTheme.mutedGray),
                ),
                const SizedBox(height: 6),
                ...order.items.map(
                  (it) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                        Flexible(
                          child: Text(
                            '${it.qtyFormatted} ${it.unit}  ',
                            style: const TextStyle(color: FccTheme.mutedGray),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          IstDate.formatRupees(it.lineTotal),
                          style: const TextStyle(fontWeight: FontWeight.w800, color: FccTheme.primaryGreen),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (order.isUnacceptedNew)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: FccTheme.primaryGreen),
                        onPressed: () async {
                          Navigator.pop(sheetCtx);
                          await _handleAccept(order);
                        },
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Accept Order'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _openWhatsApp(order),
                      icon: const Icon(Icons.chat_outlined, color: FccTheme.primaryGreen),
                      label: const Text('WhatsApp'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _callCustomer(order.phone),
                      icon: const Icon(Icons.call),
                      label: const Text('Call'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: FccTheme.dangerRed),
                      onPressed: () async {
                        Navigator.pop(sheetCtx);
                        await _confirmDeleteSingle(context, order);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String val, {bool boldValue = false}) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              flex: 2,
              fit: FlexFit.tight,
              child: Text(
                label,
                style: const TextStyle(color: FccTheme.mutedGray, fontSize: 13),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: Text(
                val,
                style: TextStyle(
                  fontWeight: boldValue ? FontWeight.w800 : FontWeight.w600,
                  fontSize: boldValue ? 15 : 13.5,
                  color: boldValue ? FccTheme.primaryGreen : FccTheme.darkText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _callCustomer(String phone) async {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      onShowMessage('Customer phone missing.', isError: true);
      return;
    }
    final uri = Uri(scheme: 'tel', path: digits);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openWhatsApp(OrderModel o) async {
    final digits = o.phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      onShowMessage('Customer phone missing.', isError: true);
      return;
    }
    final fullPhone = (digits.startsWith('91') && digits.length == 12) ? digits : '91$digits';
    final payNote = o.isPaid
        ? ' (Paid via PhonePe)'
        : ' (Payment: ${o.paymentStatus.isEmpty ? "PENDING" : o.paymentStatus})';
    final msg = 'Hello ${o.customerName}, thank you for ordering from Fresh Chicken Center!\n'
        'Items: ${o.itemsSummary}\n'
        'Total: ${IstDate.formatRupees(o.totalAmount)}$payNote\n'
        'Slot: ${o.estimatedDelivery.isEmpty ? "Same Day" : o.estimatedDelivery}\n'
        'Address: ${o.address}';
    final uri = Uri.parse('https://wa.me/$fullPhone?text=${Uri.encodeComponent(msg)}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.viewModel});
  final OrdersViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _StatTile(
                label: 'Paid Orders',
                value: '${viewModel.paidCount}',
                sub: 'Verified orders',
                color: FccTheme.darkText,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                label: 'Today (IST)',
                value: '${viewModel.todayPaidCount}',
                sub: 'Paid today',
                color: FccTheme.darkText,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _StatTile(
                label: 'Revenue',
                value: IstDate.formatRupees(viewModel.totalPaidRevenue),
                sub: 'Verified total',
                color: FccTheme.primaryGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                label: 'Pending / Failed',
                value: '${viewModel.unpaidCount}',
                sub: 'Unpaid checkouts',
                color: FccTheme.gold,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: FccTheme.mutedGray,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
              ),
              Text(
                sub,
                style: const TextStyle(fontSize: 11, color: FccTheme.mutedGray),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.displayIndex,
    required this.busy,
    required this.onAccept,
    required this.onView,
    required this.onCall,
    required this.onWhatsApp,
    required this.onDelete,
  });

  final OrderModel order;
  final int displayIndex;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onView;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isNew = order.isUnacceptedNew;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isNew ? FccTheme.gold : FccTheme.borderColor,
          width: isNew ? 1.8 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              order.customerName.isEmpty ? 'Customer' : order.customerName,
                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '#$displayIndex',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: FccTheme.mutedGray,
                            ),
                          ),
                        ],
                      ),
                      if (order.merchantOrderId.isNotEmpty)
                        Text(
                          order.merchantOrderId,
                          style: const TextStyle(fontSize: 11, color: FccTheme.mutedGray),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      IstDate.formatRupees(order.totalAmount),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: FccTheme.primaryGreen,
                      ),
                    ),
                    Text(
                      IstDate.formatDateTime(order.createdAt),
                      style: const TextStyle(fontSize: 11, color: FccTheme.mutedGray),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _payBadge(order),
                _statusBadge(order),
                if (order.area.isNotEmpty)
                  _pill(order.area, FccTheme.greenBg, FccTheme.mutedGray),
              ],
            ),
            if (order.items.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: order.items
                    .map(
                      (it) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: FccTheme.greenBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${it.name}: ${it.qtyFormatted}${it.unit}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (order.notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Note: ${order.notes}',
                style: const TextStyle(fontSize: 12, color: FccTheme.mutedGray),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isNew)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: FccTheme.primaryGreen,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onPressed: busy ? null : onAccept,
                    icon: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Accept Order'),
                  ),
                Semantics(
                  button: true,
                  label: 'View order details for ${order.customerName.isEmpty ? "Customer" : order.customerName}',
                  excludeSemantics: true,
                  child: OutlinedButton.icon(
                    onPressed: onView,
                    icon: const Icon(Icons.visibility_outlined, size: 17),
                    label: const Text('View'),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onCall,
                  icon: const Icon(Icons.call_outlined, size: 17),
                  label: Text(order.phone.isEmpty ? 'Call' : order.phone),
                ),
                Semantics(
                  button: true,
                  label: 'Message ${order.customerName.isEmpty ? "Customer" : order.customerName} on WhatsApp',
                  excludeSemantics: true,
                  child: OutlinedButton.icon(
                    onPressed: onWhatsApp,
                    icon: const Icon(Icons.chat_outlined, size: 17, color: FccTheme.primaryGreen),
                    label: const Text('WA'),
                  ),
                ),
                IconButton(
                  tooltip: 'Delete order from ${order.customerName.isEmpty ? "Customer" : order.customerName}',
                  onPressed: busy ? null : onDelete,
                  color: FccTheme.dangerRed,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _payBadge(OrderModel o) {
    if (o.isPaid) {
      return _pill('PAID · ${o.normalizedPaymentMode}', FccTheme.greenPale, FccTheme.primaryGreen);
    }
    if (o.isFailedPayment) {
      return _pill('FAILED', FccTheme.dangerBg, FccTheme.dangerRed);
    }
    return _pill('PENDING', FccTheme.goldBg, FccTheme.gold);
  }

  Widget _statusBadge(OrderModel o) {
    final label = o.orderStatus.replaceAll('_', ' ').toUpperCase();
    if (o.isUnacceptedNew) {
      return _pill('NEW ORDER', FccTheme.dangerBg, FccTheme.dangerRed);
    }
    if (o.orderStatus == 'preparing') {
      return _pill(label, FccTheme.infoBg, FccTheme.infoBlue);
    }
    return _pill(label, FccTheme.greenBg, FccTheme.mutedGray);
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}
