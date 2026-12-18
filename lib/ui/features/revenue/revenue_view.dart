import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../core/ist_date.dart';
import '../../../data/repositories/admin_repository.dart';
import '../../core/fcc_theme.dart';
import 'revenue_view_model.dart';

class RevenueView extends StatelessWidget {
  const RevenueView({
    super.key,
    required this.viewModel,
    required this.onDeleteAllOrders,
  });

  final RevenueViewModel viewModel;
  final Future<void> Function() onDeleteAllOrders;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final summary = viewModel.summary;
        return RefreshIndicator(
          color: FccTheme.primaryGreen,
          onRefresh: viewModel.loadRevenue,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
            children: [
              if (summary == null && viewModel.isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (summary == null)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No revenue data loaded.')),
                  ),
                )
              else ...[
                _buildHeroCard(summary),
                const SizedBox(height: 12),
                _buildKpiRow(summary),
                const SizedBox(height: 12),
                _buildChartCard(summary),
                const SizedBox(height: 12),
                _buildPaymentModesCard(summary),
                const SizedBox(height: 12),
                _buildTopProductsCard(summary),
                const SizedBox(height: 14),
                _buildDangerCard(context),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeroCard(RevenueSummary s) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [FccTheme.deepForest, FccTheme.primaryGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.trending_up, color: Color(0xFFD9FCE6), size: 17),
              SizedBox(width: 6),
              Text(
                'TOTAL CONFIRMED REVENUE',
                style: TextStyle(
                  color: Color(0xFFE4FAEC),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            IstDate.formatRupees(s.totalRevenue),
            style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800),
          ),
          Text(
            'Across ${s.paidOrdersCount} verified paid order${s.paidOrdersCount == 1 ? "" : "s"}',
            style: const TextStyle(color: Color(0xFFECFBF1), fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _heroMetric('Avg Order Value', IstDate.formatRupees(s.averageOrderValue))),
              Expanded(child: _heroMetric('Product Sales', IstDate.formatRupees(s.productSales))),
              Expanded(child: _heroMetric('Delivery Fees', IstDate.formatRupees(s.totalDeliveryFees))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFFDCFCE7), fontSize: 11.5)),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  Widget _buildKpiRow(RevenueSummary s) {
    return Row(
      children: [
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Today (IST)', style: TextStyle(fontSize: 12, color: FccTheme.mutedGray)),
                  const SizedBox(height: 4),
                  Text(
                    IstDate.formatRupees(s.todayRevenue),
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: FccTheme.gold),
                  ),
                  Text(
                    '${s.todayOrderCount} paid order${s.todayOrderCount == 1 ? "" : "s"}',
                    style: const TextStyle(fontSize: 11.5, color: FccTheme.mutedGray),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('This Month', style: TextStyle(fontSize: 12, color: FccTheme.mutedGray)),
                  const SizedBox(height: 4),
                  Text(
                    IstDate.formatRupees(s.monthRevenue),
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: FccTheme.primaryGreen,
                    ),
                  ),
                  Text(
                    '${s.monthOrderCount} paid order${s.monthOrderCount == 1 ? "" : "s"}',
                    style: const TextStyle(fontSize: 11.5, color: FccTheme.mutedGray),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChartCard(RevenueSummary s) {
    final buckets = s.buckets;
    final maxRev = buckets.fold<double>(1.0, (m, b) => math.max(m, b.revenue));
    final selIdx = viewModel.selectedBucketIdx;
    final selected = (selIdx != null && selIdx >= 0 && selIdx < buckets.length)
        ? buckets[selIdx]
        : (buckets.isNotEmpty ? buckets.last : null);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart, color: FccTheme.primaryGreen),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Sales Trend',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SegmentedButton<RevenuePeriod>(
              segments: const [
                ButtonSegment(value: RevenuePeriod.sevenDays, label: Text('7 Days')),
                ButtonSegment(value: RevenuePeriod.fourteenDays, label: Text('14 Days')),
                ButtonSegment(value: RevenuePeriod.monthly, label: Text('Monthly')),
              ],
              selected: {viewModel.period},
              onSelectionChanged: (sel) => viewModel.setPeriod(sel.first),
            ),
            const SizedBox(height: 14),
            if (buckets.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No paid orders yet.'),
              )
            else ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(buckets.length, (i) {
                    final b = buckets[i];
                    final pct = b.revenue > 0 ? math.max(b.revenue / maxRev, 0.08) : 0.04;
                    final isSel = i == selIdx;
                    return Semantics(
                      button: true,
                      selected: isSel,
                      label:
                          '${b.fullLabel}: ${b.orderCount} orders, ${IstDate.formatRupees(b.revenue)}',
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: () => viewModel.selectBucket(i),
                        borderRadius: BorderRadius.circular(10),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 52, minHeight: 144),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  b.revenue > 0 ? IstDate.formatRupees(b.revenue) : '₹0',
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  height: 86 * pct,
                                  width: 28,
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? FccTheme.primaryGreen
                                        : (b.revenue > 0
                                            ? FccTheme.primaryGreen2
                                            : FccTheme.inputBorder),
                                    borderRadius: BorderRadius.circular(6),
                                    border: isSel
                                        ? Border.all(color: FccTheme.deepForest, width: 2)
                                        : null,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  b.shortLabel,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              if (selected != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: FccTheme.greenPale,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${selected.fullLabel} · ${selected.orderCount} order${selected.orderCount == 1 ? "" : "s"}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        IstDate.formatRupees(selected.revenue),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: FccTheme.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentModesCard(RevenueSummary s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Payment Modes Breakdown',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (s.paymentModes.isEmpty)
              const Text('No payment mode data yet.')
            else
              ...s.paymentModes.map((m) {
                final ratio = s.totalRevenue > 0
                    ? (m.revenue / s.totalRevenue).clamp(0.02, 1.0)
                    : 0.0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${m.mode} (${m.count})',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            IstDate.formatRupees(m.revenue),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: FccTheme.primaryGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(999),
                          backgroundColor: FccTheme.greenBg,
                          color: FccTheme.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildTopProductsCard(RevenueSummary s) {
    final maxProd = s.topProducts.isNotEmpty
        ? math.max(1.0, s.topProducts.first.revenue)
        : 1.0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Top Selling Cuts',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (s.topProducts.isEmpty)
              const Text('No product sales yet.')
            else
              ...s.topProducts.map((tp) {
                final ratio = (tp.revenue / maxProd).clamp(0.04, 1.0);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${tp.name} (${tp.qty.toStringAsFixed(1)} ${tp.unit})',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            IstDate.formatRupees(tp.revenue),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: FccTheme.primaryGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(999),
                          backgroundColor: FccTheme.greenBg,
                          color: FccTheme.primaryGreen2,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildDangerCard(BuildContext context) {
    return Card(
      color: FccTheme.dangerBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: FccTheme.dangerRed.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Danger Zone',
                    style: TextStyle(fontWeight: FontWeight.w800, color: FccTheme.dangerRed),
                  ),
                  Text(
                    'Permanently removes all order and payment records.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: FccTheme.dangerRed),
              onPressed: () => _confirmDeleteAll(context),
              child: const Text('Delete All'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Delete All Order Records?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Type DELETE ALL to confirm permanent deletion:'),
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
    if (ok == true) {
      await onDeleteAllOrders();
    }
  }
}
