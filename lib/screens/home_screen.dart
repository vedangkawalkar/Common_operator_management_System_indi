import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/customer.dart';
import '../models/payment.dart';
import '../services/export_service.dart';
import '../state/cable_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/monthly_revenue_chart.dart';
import '../widgets/new_payment_sheet.dart';
import '../widgets/status_badges.dart';
import 'customer_profile_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _exportReport(
    BuildContext context,
    WidgetRef ref, {
    required bool asExcel,
  }) async {
    final store = ref.read(cableStoreProvider);
    final plans = ref.read(plansListProvider);
    final customers = ref.read(customersListProvider);
    final payments = ref.read(paymentsListProvider);
    final bestSellers = ref.read(bestSellerPlansProvider);
    final totalRevenue = ref.read(totalRevenueProvider);
    final netProfitLoss = ref.read(netProfitLossProvider);

    final reportData = OperatorReportData(
      generatedAt: DateTime.now(),
      plans: plans,
      customers: customers,
      payments: payments,
      plansById: store.plansById,
      customersById: store.customersById,
      bestSellers: bestSellers,
      totalRevenue: totalRevenue,
      operationalExpenses: store.settings.operationalExpenses,
      netProfitLoss: netProfitLoss,
    );

    try {
      final bytes = asExcel
          ? ExportService.generateExcelBytes(reportData)
          : await ExportService.generatePdfBytes(reportData);

      final result = await ExportService.exportAndSave(
        bytes: bytes,
        baseName: 'coms_report',
        extension: asExcel ? 'xlsx' : 'pdf',
        timestamp: reportData.generatedAt,
      );

      if (!context.mounted) return;
      if (result.savedByUser) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved ${result.fileName}'),
            action: SnackBarAction(
              label: 'Share',
              onPressed: () => ExportService.shareExportFile(
                result.tempFilePath,
                'COMS Operator Report',
              ),
            ),
          ),
        );
      } else {
        // Fallback if user dismissed save dialog or platform doesn't support saveFile.
        await ExportService.shareExportFile(
          result.tempFilePath,
          'COMS Operator Report',
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  Future<void> _showExpenseEditor(
    BuildContext context,
    WidgetRef ref,
    double currentExpenses,
  ) async {
    final controller = TextEditingController(
      text: currentExpenses.toStringAsFixed(
        currentExpenses == currentExpenses.roundToDouble() ? 0 : 2,
      ),
    );
    final updated = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Operational Expenses'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter total/monthly operational expenses (broadcaster fees, '
              'pole rent, staff, maintenance) to calculate net Profit / Loss.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Operational Expenses',
                prefixText: '₹ ',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = double.tryParse(controller.text.trim());
              if (val != null && val >= 0) {
                Navigator.of(ctx).pop(val);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (updated != null) {
      await ref
          .read(cableStoreProvider.notifier)
          .updateOperationalExpenses(updated);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(cableStoreProvider);
    final totalRevenue = ref.watch(totalRevenueProvider);
    final netProfit = ref.watch(netProfitLossProvider);
    final monthlyPoints = ref.watch(monthlyRevenueProvider);
    final bestSellers = ref.watch(bestSellerPlansProvider);
    final overdueList = ref.watch(overdueCustomersProvider);
    final expiredList = ref.watch(expiredCustomersProvider);
    final attentionList = ref.watch(attentionCustomersProvider);
    final payments = ref.watch(paymentsListProvider);

    final cashTotal = payments
        .where((p) => p.method == PaymentMethod.cash)
        .fold<double>(0.0, (s, p) => s + p.amount);
    final upiTotal = payments
        .where((p) => p.method == PaymentMethod.upi)
        .fold<double>(0.0, (s, p) => s + p.amount);

    final scheme = Theme.of(context).colorScheme;
    final expenses = store.settings.operationalExpenses;
    final isProfit = netProfit >= 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Operator Insights',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: StatusPill(
              label: store.isFirebaseBacked ? 'Firebase Live' : 'Local Preview',
              backgroundColor: store.isFirebaseBacked
                  ? const Color(0xFFDCFCE7)
                  : scheme.secondaryContainer,
              foregroundColor: store.isFirebaseBacked
                  ? AppTheme.profitColor
                  : scheme.onSecondaryContainer,
              icon: store.isFirebaseBacked
                  ? Icons.cloud_done_outlined
                  : Icons.offline_bolt_outlined,
              compact: true,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showNewPaymentSheet(context),
        icon: const Icon(Icons.add_card_rounded),
        label: const Text('New Payment'),
      ),
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                if (!store.isFirebaseBacked)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: scheme.tertiaryContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: scheme.onTertiaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Running in local preview with sample seed data. '
                                'Run `firebase login` and `flutterfire configure` '
                                'to connect Cloud Firestore.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onTertiaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // 1. Total Revenue & Profit/Loss
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 600;
                    final revenueCard = _MetricCard(
                      title: 'Total Revenue',
                      value: formatCurrency(totalRevenue),
                      subtitle:
                          'Cash ${formatCurrency(cashTotal)} • UPI ${formatCurrency(upiTotal)}',
                      icon: Icons.account_balance_wallet_outlined,
                      accentColor: scheme.primary,
                      trailing: FilledButton.tonalIcon(
                        onPressed: () => showNewPaymentSheet(context),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Collect'),
                      ),
                    );

                    final profitCard = _MetricCard(
                      title: isProfit ? 'Net Profit' : 'Net Loss',
                      value: formatCurrency(netProfit.abs()),
                      prefix: isProfit ? '+' : '-',
                      subtitle: 'Expenses: ${formatCurrency(expenses)}',
                      icon: isProfit
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                      accentColor:
                          isProfit ? AppTheme.profitColor : AppTheme.lossColor,
                      trailing: OutlinedButton.icon(
                        onPressed: () =>
                            _showExpenseEditor(context, ref, expenses),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Expenses'),
                      ),
                    );

                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(child: revenueCard),
                          const SizedBox(width: 12),
                          Expanded(child: profitCard),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        revenueCard,
                        const SizedBox(height: 12),
                        profitCard,
                      ],
                    );
                  },
                ),

                const SizedBox(height: 16),

                // 2. Monthly Revenue Chart
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bar_chart_rounded,
                                color: scheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Monthly Revenue (Last 6 Months)',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Collected cash & UPI payments per month',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 18),
                        MonthlyRevenueChart(points: monthlyPoints),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 3. Best-Seller Plans
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.workspace_premium_outlined,
                                color: scheme.primary),
                            const SizedBox(width: 8),
                            Text(
                              'Best-Seller Plans',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (bestSellers.isEmpty)
                          const Text('No plans created yet.')
                        else
                          ...List.generate(bestSellers.length, (i) {
                            final item = bestSellers[i];
                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: i == bestSellers.length - 1 ? 0 : 10,
                              ),
                              child: _BestSellerTile(
                                rank: i + 1,
                                performance: item,
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 4. Overdue & Expired Plans
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.notifications_active_outlined,
                              color: AppTheme.warningColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Overdue & Expired Plans',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            StatusPill(
                              label: '${overdueList.length} Overdue',
                              backgroundColor: const Color(0xFFFEE2E2),
                              foregroundColor: AppTheme.lossColor,
                              icon: Icons.warning_amber_rounded,
                            ),
                            StatusPill(
                              label: '${expiredList.length} Expired',
                              backgroundColor: const Color(0xFFFEF3C7),
                              foregroundColor: AppTheme.warningColor,
                              icon: Icons.event_busy_outlined,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (attentionList.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.check_circle_outline,
                                  color: AppTheme.profitColor,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'All subscribers are active and settled!',
                                    style: TextStyle(
                                      color: AppTheme.profitColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ...attentionList.map(
                            (customer) => _AttentionCustomerRow(
                              customer: customer,
                              planName: store.plansById[customer.activePlanId]
                                      ?.name ??
                                  'Plan',
                              onOpenProfile: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => CustomerProfileScreen(
                                      customerId: customer.id,
                                    ),
                                  ),
                                );
                              },
                              onRecordPayment: () => showNewPaymentSheet(
                                context,
                                initialCustomerId: customer.id,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 5. Download / Export Data (Excel & PDF)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.download_for_offline_outlined,
                                color: scheme.primary),
                            const SizedBox(width: 8),
                            Text(
                              'Download Operator Data',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Export summary, customers, plans, and payment '
                          'history to Excel (.xlsx) or PDF (.pdf).',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () => _exportReport(
                                  context,
                                  ref,
                                  asExcel: true,
                                ),
                                icon: const Icon(Icons.table_chart_outlined),
                                label: const Text('Excel (.xlsx)'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => _exportReport(
                                  context,
                                  ref,
                                  asExcel: false,
                                ),
                                icon: const Icon(Icons.picture_as_pdf_outlined),
                                label: const Text('PDF (.pdf)'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    this.prefix = '',
    this.trailing,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final String prefix;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accentColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$prefix$value',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class _BestSellerTile extends StatelessWidget {
  const _BestSellerTile({
    required this.rank,
    required this.performance,
  });

  final int rank;
  final PlanPerformance performance;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final plan = performance.plan;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor:
                rank == 1 ? scheme.primary : scheme.secondaryContainer,
            foregroundColor:
                rank == 1 ? scheme.onPrimary : scheme.onSecondaryContainer,
            child: Text(
              '#$rank',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${performance.activeSubscribers} active (${performance.totalSubscribers} total) • ${formatCurrency(plan.price)}/${plan.billingCycleDays}d',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          Text(
            formatCurrency(performance.totalRevenue),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AttentionCustomerRow extends StatelessWidget {
  const _AttentionCustomerRow({
    required this.customer,
    required this.planName,
    required this.onOpenProfile,
    required this.onRecordPayment,
  });

  final Customer customer;
  final String planName;
  final VoidCallback onOpenProfile;
  final VoidCallback onRecordPayment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onOpenProfile,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customer.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$planName • Ends ${formatDate(customer.planEndDate)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 6),
                  CustomerStatusBadges(customer: customer, compact: true),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: onRecordPayment,
              child: const Text('Pay'),
            ),
          ],
        ),
      ),
    );
  }
}
