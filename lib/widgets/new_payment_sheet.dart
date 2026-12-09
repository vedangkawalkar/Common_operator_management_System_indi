import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/customer.dart';
import '../models/payment.dart';
import '../models/plan.dart';
import '../state/cable_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Opens the New Payment / Add Customer modal bottom sheet.
/// If [initialCustomerId] is provided, opens directly in Existing Customer mode
/// with that customer pre-selected.
Future<void> showNewPaymentSheet(
  BuildContext context, {
  String? initialCustomerId,
  bool startInNewCustomerMode = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => NewPaymentSheet(
      initialCustomerId: initialCustomerId,
      startInNewCustomerMode: startInNewCustomerMode,
    ),
  );
}

class NewPaymentSheet extends ConsumerStatefulWidget {
  const NewPaymentSheet({
    super.key,
    this.initialCustomerId,
    this.startInNewCustomerMode = false,
  });

  final String? initialCustomerId;
  final bool startInNewCustomerMode;

  @override
  ConsumerState<NewPaymentSheet> createState() => _NewPaymentSheetState();
}

class _NewPaymentSheetState extends ConsumerState<NewPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneStbCtrl = TextEditingController();
  final _cyclesCtrl = TextEditingController(text: '1');
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late bool _isNewCustomer;
  String? _selectedCustomerId;
  String? _selectedPlanId;
  int _cycles = 1;
  PaymentMethod _method = PaymentMethod.upi;
  bool _renewOrSwitchPlan = true;
  bool _autoAmount = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _isNewCustomer = widget.startInNewCustomerMode;
    _selectedCustomerId = widget.initialCustomerId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneStbCtrl.dispose();
    _cyclesCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setCycles(int next) {
    final clamped = next < 1 ? 1 : next;
    setState(() {
      _cycles = clamped;
      _cyclesCtrl.text = '$clamped';
    });
  }

  void _syncDefaultsIfNeeded(
    List<Customer> customers,
    List<Plan> plans,
    Map<String, Customer> customersById,
    Map<String, Plan> plansById,
  ) {
    if (plans.isEmpty) return;

    if (!_isNewCustomer) {
      if (_selectedCustomerId == null ||
          !customersById.containsKey(_selectedCustomerId)) {
        if (customers.isEmpty) {
          _isNewCustomer = true;
        } else {
          _selectedCustomerId = customers.first.id;
          final c = customers.first;
          _selectedPlanId = plansById.containsKey(c.activePlanId)
              ? c.activePlanId
              : plans.first.id;
          _renewOrSwitchPlan =
              c.isExpiredAt(DateTime.now()) || !c.isOverdue;
        }
      } else if (_selectedPlanId == null) {
        final c = customersById[_selectedCustomerId]!;
        _selectedPlanId = plansById.containsKey(c.activePlanId)
            ? c.activePlanId
            : plans.first.id;
        _renewOrSwitchPlan =
            c.isExpiredAt(DateTime.now()) || !c.isOverdue;
      }
    }

    _selectedPlanId ??= plans.first.id;
    if (!plansById.containsKey(_selectedPlanId)) {
      _selectedPlanId = plans.first.id;
    }

    if (_autoAmount) {
      final computed = _computeAutoAmount(
        customersById: customersById,
        plansById: plansById,
      );
      final formatted = computed.toStringAsFixed(
        computed == computed.roundToDouble() ? 0 : 2,
      );
      if (_amountCtrl.text != formatted) {
        _amountCtrl.text = formatted;
      }
    }
  }

  double _computeAutoAmount({
    required Map<String, Customer> customersById,
    required Map<String, Plan> plansById,
  }) {
    final plan = plansById[_selectedPlanId];
    if (plan == null) return 0.0;

    final totalPlanCharge = plan.price * _cycles;

    if (_isNewCustomer) {
      return totalPlanCharge;
    }

    final customer = customersById[_selectedCustomerId];
    if (customer == null) return totalPlanCharge;

    if (_renewOrSwitchPlan) {
      final total = customer.balanceDue + totalPlanCharge;
      return total > 0 ? total : 0.0;
    } else {
      return customer.balanceDue > 0 ? customer.balanceDue : plan.price;
    }
  }

  double _previewBalance({
    required Map<String, Customer> customersById,
    required Map<String, Plan> plansById,
  }) {
    final plan = plansById[_selectedPlanId];
    final entered = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    if (plan == null) return 0.0;

    final totalPlanCharge = plan.price * _cycles;

    if (_isNewCustomer) {
      return totalPlanCharge - entered;
    }

    final customer = customersById[_selectedCustomerId];
    if (customer == null) return 0.0;

    if (_renewOrSwitchPlan) {
      return customer.balanceDue + totalPlanCharge - entered;
    } else {
      return customer.balanceDue - entered;
    }
  }

  Future<void> _submit(
    Map<String, Customer> customersById,
    Map<String, Plan> plansById,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedPlanId == null || !plansById.containsKey(_selectedPlanId)) {
      return;
    }

    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    setState(() => _submitting = true);

    try {
      final notifier = ref.read(cableStoreProvider.notifier);
      if (_isNewCustomer) {
        await notifier.addCustomer(
          name: _nameCtrl.text,
          phoneOrStbId: _phoneStbCtrl.text,
          planId: _selectedPlanId!,
          method: _method,
          amountPaid: amount,
          cycles: _cycles,
          note: _noteCtrl.text,
        );
      } else {
        await notifier.recordPayment(
          customerId: _selectedCustomerId!,
          planId: _selectedPlanId!,
          method: _method,
          amountPaid: amount,
          renewOrSwitchPlan: _renewOrSwitchPlan,
          cycles: _cycles,
          note: _noteCtrl.text,
        );
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isNewCustomer
                  ? 'Customer added & payment recorded (${formatCurrency(amount)})'
                  : 'Payment of ${formatCurrency(amount)} recorded',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(cableStoreProvider);
    final customers = ref.watch(customersListProvider);
    final plans = ref.watch(plansListProvider);
    final scheme = Theme.of(context).colorScheme;

    _syncDefaultsIfNeeded(
      customers,
      plans,
      store.customersById,
      store.plansById,
    );

    if (plans.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.tv_off_rounded, size: 48, color: scheme.outline),
            const SizedBox(height: 12),
            const Text(
              'Please create at least one Plan first before adding customers or payments.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    }

    final selectedCustomer =
        _isNewCustomer ? null : store.customersById[_selectedCustomerId];
    final previewBal = _previewBalance(
      customersById: store.customersById,
      plansById: store.plansById,
    );
    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: bottomInset + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isNewCustomer ? 'New Customer & Payment' : 'Record Payment',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              if (customers.isNotEmpty)
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment<bool>(
                      value: false,
                      icon: Icon(Icons.person_outline),
                      label: Text('Existing Customer'),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      icon: Icon(Icons.person_add_alt_1_outlined),
                      label: Text('New Customer'),
                    ),
                  ],
                  selected: {_isNewCustomer},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _isNewCustomer = selection.first;
                      _autoAmount = true;
                      if (!_isNewCustomer && _selectedCustomerId == null) {
                        _selectedCustomerId = customers.first.id;
                      }
                    });
                  },
                ),
              const SizedBox(height: 16),
              if (_isNewCustomer) ...[
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Customer Name',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Enter customer name'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneStbCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Phone / STB ID',
                    hintText: 'e.g. 9820011223 / STB-1099',
                    prefixIcon: Icon(Icons.router_outlined),
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Enter phone or STB ID'
                      : null,
                ),
                const SizedBox(height: 12),
              ] else ...[
                DropdownButtonFormField<String>(
                  initialValue: _selectedCustomerId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Customer',
                    prefixIcon: Icon(Icons.person_search_outlined),
                  ),
                  items: customers.map((c) {
                    final dueTag = c.isOverdue
                        ? 'Due ${formatCurrency(c.balanceDue)}'
                        : c.isOverpaid
                            ? 'Credit ${formatCurrency(c.balanceDue.abs())}'
                            : 'Settled';
                    return DropdownMenuItem<String>(
                      value: c.id,
                      child: Text(
                        '${c.name} ($dueTag)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    final c = store.customersById[val];
                    setState(() {
                      _selectedCustomerId = val;
                      if (c != null &&
                          store.plansById.containsKey(c.activePlanId)) {
                        _selectedPlanId = c.activePlanId;
                      }
                      _renewOrSwitchPlan = c == null
                          ? true
                          : (c.isExpiredAt(DateTime.now()) || !c.isOverdue);
                    });
                  },
                ),
                if (selectedCustomer != null) ...[
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Renew or switch plan cycle'),
                    subtitle: Text(
                      _renewOrSwitchPlan
                          ? 'Adds selected plan charge & extends cycle by plan days'
                          : 'Settles existing balance only (keeps current dates)',
                    ),
                    value: _renewOrSwitchPlan,
                    onChanged: (v) {
                      setState(() {
                        _renewOrSwitchPlan = v;
                      });
                    },
                  ),
                ],
                const SizedBox(height: 8),
              ],
              if (_isNewCustomer || _renewOrSwitchPlan) ...[
                DropdownButtonFormField<String>(
                  initialValue: _selectedPlanId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Plan',
                    prefixIcon: Icon(Icons.live_tv_outlined),
                  ),
                  items: plans.map((p) {
                    return DropdownMenuItem<String>(
                      value: p.id,
                      child: Text(
                        '${p.name} • ${formatCurrency(p.price)} (${p.hdChannelsCount} HD + ${p.nonHdChannelsCount} SD)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _selectedPlanId = val);
                  },
                ),
                const SizedBox(height: 12),
                Builder(
                  builder: (context) {
                    final selectedPlan = store.plansById[_selectedPlanId];
                    final totalDays =
                        (selectedPlan?.billingCycleDays ?? 30) * _cycles;
                    final totalCharge = (selectedPlan?.price ?? 0) * _cycles;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _cyclesCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Number of Cycles',
                                  prefixIcon: const Icon(Icons.repeat_rounded),
                                  helperText: selectedPlan != null
                                      ? '$totalDays days • Plan total ${formatCurrency(totalCharge)}'
                                      : null,
                                ),
                                onChanged: (val) {
                                  final parsed = int.tryParse(val.trim());
                                  if (parsed != null && parsed >= 1) {
                                    setState(() => _cycles = parsed);
                                  }
                                },
                                validator: (val) {
                                  final parsed =
                                      int.tryParse((val ?? '').trim());
                                  if (parsed == null || parsed < 1) {
                                    return 'Enter >= 1';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton.filledTonal(
                                    tooltip: 'Decrease cycles',
                                    onPressed: _cycles > 1
                                        ? () => _setCycles(_cycles - 1)
                                        : null,
                                    icon: const Icon(Icons.remove),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton.filledTonal(
                                    tooltip: 'Increase cycles',
                                    onPressed: () => _setCycles(_cycles + 1),
                                    icon: const Icon(Icons.add),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
              ],
              Text(
                'Payment Method',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              SegmentedButton<PaymentMethod>(
                segments: const [
                  ButtonSegment(
                    value: PaymentMethod.cash,
                    icon: Icon(Icons.payments_outlined),
                    label: Text('Cash'),
                  ),
                  ButtonSegment(
                    value: PaymentMethod.upi,
                    icon: Icon(Icons.qr_code_2_rounded),
                    label: Text('UPI'),
                  ),
                ],
                selected: {_method},
                onSelectionChanged: (s) => setState(() => _method = s.first),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Payment Amount',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  ChoiceChip(
                    label: Text(_autoAmount ? 'Automatic' : 'Manual'),
                    selected: _autoAmount,
                    onSelected: (selected) {
                      setState(() {
                        _autoAmount = selected;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _amountCtrl,
                readOnly: _autoAmount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: _autoAmount
                      ? 'Auto-filled Amount'
                      : 'Manual Amount Collected',
                  prefixText: '₹ ',
                  helperText: _autoAmount
                      ? 'Tap chip above to enter partial or advance amount'
                      : 'Less = overdue balance • More = advance credit',
                ),
                onChanged: (_) => setState(() {}),
                validator: (val) {
                  final parsed = double.tryParse((val ?? '').trim());
                  if (parsed == null || parsed < 0) {
                    return 'Enter a valid non-negative amount';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              _BalancePreviewBanner(balanceDueAfter: previewBal),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'e.g. GPay ref, doorstep cash',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _submitting
                    ? null
                    : () => _submit(store.customersById, store.plansById),
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  _isNewCustomer ? 'Save Customer & Payment' : 'Confirm Payment',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BalancePreviewBanner extends StatelessWidget {
  const _BalancePreviewBanner({required this.balanceDueAfter});

  final double balanceDueAfter;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final IconData icon;
    final String text;

    if (balanceDueAfter > 0.009) {
      bg = const Color(0xFFFEE2E2);
      fg = AppTheme.lossColor;
      icon = Icons.warning_amber_rounded;
      text = 'Balance after payment: ${formatCurrency(balanceDueAfter)} Overdue';
    } else if (balanceDueAfter < -0.009) {
      bg = const Color(0xFFCCFBF1);
      fg = AppTheme.creditColor;
      icon = Icons.savings_outlined;
      text =
          'Balance after payment: ${formatCurrency(balanceDueAfter.abs())} Advance Credit';
    } else {
      bg = const Color(0xFFDCFCE7);
      fg = AppTheme.profitColor;
      icon = Icons.verified_outlined;
      text = 'Balance after payment: Settled (₹0)';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
