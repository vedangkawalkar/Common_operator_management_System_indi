import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/customer.dart';
import '../models/payment.dart';
import '../state/cable_store.dart';
import '../utils/formatters.dart';
import '../widgets/new_payment_sheet.dart';
import '../widgets/status_badges.dart';
import 'customer_profile_screen.dart';

enum CustomerFilter {
  all('All'),
  overdue('Overdue'),
  overpaid('Overpaid'),
  active('Active'),
  expired('Expired');

  const CustomerFilter(this.label);
  final String label;
}

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _searchCtrl = TextEditingController();
  CustomerFilter _filter = CustomerFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Customer> _applyFilters(
    List<Customer> all,
    Map<String, String> planNamesById,
  ) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final now = DateTime.now();

    return all.where((c) {
      final matchesFilter = switch (_filter) {
        CustomerFilter.all => true,
        CustomerFilter.overdue => c.isOverdue,
        CustomerFilter.overpaid => c.isOverpaid,
        CustomerFilter.active => !c.isExpiredAt(now),
        CustomerFilter.expired => c.isExpiredAt(now),
      };
      if (!matchesFilter) return false;

      if (query.isEmpty) return true;
      final planName = (planNamesById[c.activePlanId] ?? '').toLowerCase();
      return c.name.toLowerCase().contains(query) ||
          c.phoneOrStbId.toLowerCase().contains(query) ||
          planName.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(cableStoreProvider);
    final customers = ref.watch(customersListProvider);
    final planNamesById = {
      for (final entry in store.plansById.entries) entry.key: entry.value.name,
    };
    final filtered = _applyFilters(customers, planNamesById);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Customers (${customers.length})',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => showNewPaymentSheet(
                context,
                startInNewCustomerMode: true,
              ),
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('Add Customer'),
            ),
          ),
        ],
      ),
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by name, phone, STB ID, or plan',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: CustomerFilter.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final f = CustomerFilter.values[idx];
                      return FilterChip(
                        label: Text(f.label),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'No customers match the current search/filter.',
                              style: TextStyle(color: scheme.onSurfaceVariant),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            final customer = filtered[idx];
                            final planName =
                                planNamesById[customer.activePlanId] ??
                                    customer.activePlanId;
                            final customerPayments = ref.watch(
                              customerPaymentsProvider(customer.id),
                            );
                            final lastPayment = customerPayments.isNotEmpty
                                ? customerPayments.first
                                : null;

                            return _CustomerCard(
                              customer: customer,
                              planName: planName,
                              lastPayment: lastPayment,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => CustomerProfileScreen(
                                      customerId: customer.id,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.planName,
    required this.lastPayment,
    required this.onTap,
  });

  final Customer customer;
  final String planName;
  final Payment? lastPayment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Text(
                      customer.name.isEmpty
                          ? '?'
                          : customer.name[0].toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customer.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${customer.phoneOrStbId} • $planName',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              const SizedBox(height: 10),
              CustomerStatusBadges(customer: customer, compact: true),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.receipt_outlined,
                      size: 15,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        lastPayment == null
                            ? 'Last payment: None recorded'
                            : 'Last payment: ${formatCurrency(lastPayment!.amount)} (${lastPayment!.method.label}) on ${formatDate(lastPayment!.timestamp)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
