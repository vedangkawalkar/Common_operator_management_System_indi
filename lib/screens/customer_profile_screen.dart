import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/customer.dart';
import '../state/cable_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/new_payment_sheet.dart';
import '../widgets/status_badges.dart';

/// Displays full customer details: status, active plan dates, balance,
/// complete plan history, complete payment history, and delete option.
class CustomerProfileScreen extends ConsumerStatefulWidget {
  const CustomerProfileScreen({
    super.key,
    required this.customerId,
  });

  final String customerId;

  @override
  ConsumerState<CustomerProfileScreen> createState() =>
      _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends ConsumerState<CustomerProfileScreen> {
  bool _deleting = false;

  Future<void> _confirmAndDelete(Customer customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Customer?'),
        content: Text(
          'This will permanently remove "${customer.name}" and their payment '
          'history from your records.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(cableStoreProvider.notifier).deleteCustomer(customer.id);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted ${customer.name}')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete customer: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(cableStoreProvider);
    final customer = store.customersById[widget.customerId];

    if (customer == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Customer Profile')),
        body: const Center(child: Text('Customer not found.')),
      );
    }

    final activePlan = store.plansById[customer.activePlanId];
    final payments = ref.watch(customerPaymentsProvider(widget.customerId));
    final planHistory = customer.planHistory.reversed.toList();
    final scheme = Theme.of(context).colorScheme;

    final String balanceText;
    final Color balanceColor;
    if (customer.isOverdue) {
      balanceText = '${formatCurrency(customer.balanceDue)} Overdue';
      balanceColor = AppTheme.lossColor;
    } else if (customer.isOverpaid) {
      balanceText =
          '${formatCurrency(customer.balanceDue.abs())} Advance Credit';
      balanceColor = AppTheme.creditColor;
    } else {
      balanceText = 'Settled (₹0)';
      balanceColor = AppTheme.profitColor;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          customer.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Delete Customer',
            onPressed: _deleting ? null : () => _confirmAndDelete(customer),
            icon: Icon(Icons.delete_outline, color: scheme.error),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _deleting
            ? null
            : () => showNewPaymentSheet(
                  context,
                  initialCustomerId: customer.id,
                ),
        icon: const Icon(Icons.payments_outlined),
        label: const Text('Record Payment'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          // Summary card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: scheme.primaryContainer,
                        foregroundColor: scheme.onPrimaryContainer,
                        child: Text(
                          customer.name.isEmpty
                              ? '?'
                              : customer.name[0].toUpperCase(),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              customer.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              customer.phoneOrStbId,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  CustomerStatusBadges(customer: customer),
                  const Divider(height: 24),
                  _InfoRow(
                    label: 'Active Plan',
                    value: activePlan != null
                        ? '${activePlan.name} (${formatCurrency(activePlan.price)})'
                        : customer.activePlanId,
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    label: 'Current Cycle',
                    value:
                        '${formatDate(customer.planStartDate)} → ${formatDate(customer.planEndDate)}',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    label: 'Account Balance',
                    value: balanceText,
                    valueColor: balanceColor,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.error,
                        side: BorderSide(
                          color: scheme.error.withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed:
                          _deleting ? null : () => _confirmAndDelete(customer),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Delete Customer'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Payment History
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.receipt_long_outlined, color: scheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Payment History (${payments.length})',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (payments.isEmpty)
                    Text(
                      'No payments recorded yet.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    )
                  else
                    ...payments.map((p) {
                      final planName = store.plansById[p.planId]?.name ??
                          (p.planNameSnapshot.isNotEmpty
                              ? p.planNameSnapshot
                              : p.planId);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        formatCurrency(p.amount),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      PaymentMethodBadge(method: p.method),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$planName • ${formatDateTime(p.timestamp)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                  if (p.note.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      p.note,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Plan History
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.history_rounded, color: scheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Plan History (${planHistory.length})',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (planHistory.isEmpty)
                    Text(
                      'No plan history entries.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    )
                  else
                    ...planHistory.map(
                      (entry) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.planNameSnapshot,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${formatDate(entry.startDate)} → ${formatDate(entry.endDate)} (${entry.billingCycleDaysSnapshot} days)',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatCurrency(entry.priceSnapshot),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 125,
          child: Text(
            label,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: valueColor ?? scheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
