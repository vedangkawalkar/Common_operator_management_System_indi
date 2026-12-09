import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/customer.dart';
import '../models/payment.dart';
import '../models/plan.dart';
import '../repositories/cable_repository.dart';
import '../repositories/in_memory_cable_repository.dart';
import '../utils/formatters.dart';

const _uuid = Uuid();

/// Override this provider at app root with [FirestoreCableRepository] when
/// Firebase is configured, or [InMemoryCableRepository] for preview/tests.
final cableRepositoryProvider = Provider<CableRepository>((ref) {
  final repo = InMemoryCableRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

/// Single normalized reactive state store for plans, customers, payments, and settings.
class NormalizedCableState {
  const NormalizedCableState({
    this.plansById = const {},
    this.customersById = const {},
    this.paymentsById = const {},
    this.settings = const AppSettings(),
    this.isLoading = true,
    this.isFirebaseBacked = false,
    this.errorMessage,
  });

  final Map<String, Plan> plansById;
  final Map<String, Customer> customersById;
  final Map<String, Payment> paymentsById;
  final AppSettings settings;
  final bool isLoading;
  final bool isFirebaseBacked;
  final String? errorMessage;

  NormalizedCableState copyWith({
    Map<String, Plan>? plansById,
    Map<String, Customer>? customersById,
    Map<String, Payment>? paymentsById,
    AppSettings? settings,
    bool? isLoading,
    bool? isFirebaseBacked,
    String? errorMessage,
    bool clearError = false,
  }) {
    return NormalizedCableState(
      plansById: plansById ?? this.plansById,
      customersById: customersById ?? this.customersById,
      paymentsById: paymentsById ?? this.paymentsById,
      settings: settings ?? this.settings,
      isLoading: isLoading ?? this.isLoading,
      isFirebaseBacked: isFirebaseBacked ?? this.isFirebaseBacked,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final cableStoreProvider =
    NotifierProvider<CableStoreNotifier, NormalizedCableState>(
  CableStoreNotifier.new,
);

class CableStoreNotifier extends Notifier<NormalizedCableState> {
  final List<StreamSubscription<dynamic>> _subs = [];
  bool _hasPlans = false;
  bool _hasCustomers = false;
  bool _hasPayments = false;
  bool _hasSettings = false;
  bool _seedCompleted = false;

  @override
  NormalizedCableState build() {
    final repo = ref.watch(cableRepositoryProvider);
    _subs.clear();
    _hasPlans = false;
    _hasCustomers = false;
    _hasPayments = false;
    _hasSettings = false;
    _seedCompleted = false;

    ref.onDispose(() {
      for (final sub in _subs) {
        sub.cancel();
      }
      _subs.clear();
    });

    _listenToRepository(repo);

    return NormalizedCableState(
      isLoading: true,
      isFirebaseBacked: repo.isFirebaseBacked,
    );
  }

  void _listenToRepository(CableRepository repo) {
    _subs.add(
      repo.watchPlans().listen(
        (plans) {
          _hasPlans = true;
          state = state.copyWith(
            plansById: {for (final p in plans) p.id: p},
            isLoading: !_allStreamsReady,
            clearError: true,
          );
        },
        onError: (Object err) => _setError(err),
      ),
    );

    _subs.add(
      repo.watchCustomers().listen(
        (customers) {
          _hasCustomers = true;
          state = state.copyWith(
            customersById: {for (final c in customers) c.id: c},
            isLoading: !_allStreamsReady,
            clearError: true,
          );
        },
        onError: (Object err) => _setError(err),
      ),
    );

    _subs.add(
      repo.watchPayments().listen(
        (payments) {
          _hasPayments = true;
          state = state.copyWith(
            paymentsById: {for (final p in payments) p.id: p},
            isLoading: !_allStreamsReady,
            clearError: true,
          );
        },
        onError: (Object err) => _setError(err),
      ),
    );

    _subs.add(
      repo.watchSettings().listen(
        (settings) {
          _hasSettings = true;
          state = state.copyWith(
            settings: settings,
            isLoading: !_allStreamsReady,
            clearError: true,
          );
        },
        onError: (Object err) => _setError(err),
      ),
    );

    // Seed realistic sample data on first launch if store is empty.
    Future.microtask(() async {
      try {
        await repo.seedInitialDataIfNeeded();
        _seedCompleted = true;
        if (_allStreamsReady && state.isLoading) {
          state = state.copyWith(isLoading: false);
        }
      } catch (e) {
        _seedCompleted = true;
        _setError(e);
      }
    });
  }

  bool get _allStreamsReady =>
      _hasPlans &&
      _hasCustomers &&
      _hasPayments &&
      _hasSettings &&
      _seedCompleted;

  void _setError(Object err) {
    debugPrint('CableStore error: $err');
    state = state.copyWith(
      isLoading: false,
      errorMessage: err.toString(),
    );
  }

  Future<Plan> addPlan({
    required String name,
    required int hdChannelsCount,
    required int nonHdChannelsCount,
    required double price,
    int billingCycleDays = 30,
  }) async {
    final repo = ref.read(cableRepositoryProvider);
    final plan = Plan(
      id: 'plan_${_uuid.v4()}',
      name: name.trim(),
      hdChannelsCount: hdChannelsCount,
      nonHdChannelsCount: nonHdChannelsCount,
      price: price,
      billingCycleDays: billingCycleDays,
    );
    await repo.addPlan(plan);
    return plan;
  }

  /// Updates plan metadata/channels/price for future renewals without altering
  /// existing [Payment] records or [PlanHistoryEntry] snapshots.
  Future<void> updatePlan(Plan updatedPlan) async {
    final repo = ref.read(cableRepositoryProvider);
    await repo.updatePlan(updatedPlan);
  }

  /// Creates a new customer with an initial plan subscription for [cycles]
  /// billing cycles (default 1) and optional initial payment. Automatically
  /// computes [Customer.balanceDue] (`plan.price * cycles - amountPaid`):
  /// positive = overdue, negative = overpaid credit.
  Future<Customer> addCustomer({
    required String name,
    required String phoneOrStbId,
    required String planId,
    required PaymentMethod method,
    required double amountPaid,
    int cycles = 1,
    String note = '',
    DateTime? startDate,
  }) async {
    final plan = state.plansById[planId];
    if (plan == null) {
      throw StateError('Selected plan ($planId) was not found.');
    }

    final repo = ref.read(cableRepositoryProvider);
    final effectiveCycles = cycles < 1 ? 1 : cycles;
    final totalDays = plan.billingCycleDays * effectiveCycles;
    final totalPlanCharge = plan.price * effectiveCycles;
    final now = startDate ?? DateTime.now();
    final endDate = now.add(Duration(days: totalDays));
    final customerId = 'cust_${_uuid.v4()}';

    final sanitizedPaid = amountPaid < 0 ? 0.0 : amountPaid;
    final balanceDue = totalPlanCharge - sanitizedPaid;

    Payment? initialPayment;
    final paymentIds = <String>[];
    if (sanitizedPaid > 0) {
      final paymentId = 'pay_${_uuid.v4()}';
      final defaultNote = effectiveCycles > 1
          ? 'Initial activation ($effectiveCycles cycles)'
          : 'Initial activation';
      initialPayment = Payment(
        id: paymentId,
        customerId: customerId,
        planId: plan.id,
        planNameSnapshot: plan.name,
        amount: sanitizedPaid,
        method: method,
        timestamp: now,
        note: note.trim().isEmpty ? defaultNote : note.trim(),
      );
      paymentIds.add(paymentId);
    }

    final historyPlanName = effectiveCycles > 1
        ? '${plan.name} ($effectiveCycles cycles)'
        : plan.name;

    final customer = Customer(
      id: customerId,
      name: name.trim(),
      phoneOrStbId: phoneOrStbId.trim(),
      activePlanId: plan.id,
      planStartDate: now,
      planEndDate: endDate,
      balanceDue: balanceDue,
      planHistory: [
        PlanHistoryEntry(
          planId: plan.id,
          planNameSnapshot: historyPlanName,
          priceSnapshot: totalPlanCharge,
          billingCycleDaysSnapshot: totalDays,
          startDate: now,
          endDate: endDate,
          assignedAt: now,
        ),
      ],
      paymentHistory: paymentIds,
    );

    await repo.addCustomerWithInitialPayment(
      customer: customer,
      initialPayment: initialPayment,
    );
    return customer;
  }

  /// Records a payment for an existing customer, either settling existing dues
  /// (`renewOrSwitchPlan = false`) or renewing/switching to [planId] for [cycles]
  /// billing cycles (`renewOrSwitchPlan = true`, default 1 cycle).
  Future<void> recordPayment({
    required String customerId,
    required String planId,
    required PaymentMethod method,
    required double amountPaid,
    required bool renewOrSwitchPlan,
    int cycles = 1,
    String note = '',
    DateTime? timestamp,
  }) async {
    final customer = state.customersById[customerId];
    if (customer == null) {
      throw StateError('Customer ($customerId) was not found.');
    }
    final plan = state.plansById[planId];
    if (plan == null) {
      throw StateError('Plan ($planId) was not found.');
    }

    final repo = ref.read(cableRepositoryProvider);
    final effectiveCycles = cycles < 1 ? 1 : cycles;
    final totalDays = plan.billingCycleDays * effectiveCycles;
    final totalPlanCharge = plan.price * effectiveCycles;
    final now = timestamp ?? DateTime.now();
    final sanitizedPaid = amountPaid < 0 ? 0.0 : amountPaid;

    double nextBalance = customer.balanceDue;
    String nextPlanId = customer.activePlanId;
    DateTime nextStart = customer.planStartDate;
    DateTime nextEnd = customer.planEndDate;
    final nextPlanHistory = List<PlanHistoryEntry>.from(customer.planHistory);

    if (renewOrSwitchPlan) {
      nextBalance = customer.balanceDue + totalPlanCharge - sanitizedPaid;
      // If renewing the same active plan before expiry, extend from planEndDate.
      final extendFromExisting = customer.activePlanId == plan.id &&
          customer.planEndDate.isAfter(now);
      nextStart = extendFromExisting ? customer.planEndDate : now;
      nextEnd = nextStart.add(Duration(days: totalDays));
      nextPlanId = plan.id;
      final historyPlanName = effectiveCycles > 1
          ? '${plan.name} ($effectiveCycles cycles)'
          : plan.name;
      nextPlanHistory.add(
        PlanHistoryEntry(
          planId: plan.id,
          planNameSnapshot: historyPlanName,
          priceSnapshot: totalPlanCharge,
          billingCycleDaysSnapshot: totalDays,
          startDate: nextStart,
          endDate: nextEnd,
          assignedAt: now,
        ),
      );
    } else {
      nextBalance = customer.balanceDue - sanitizedPaid;
    }

    // Normalize tiny floating point residuals around zero.
    if (nextBalance.abs() < 0.01) {
      nextBalance = 0.0;
    }

    Payment? payment;
    final nextPaymentHistory = List<String>.from(customer.paymentHistory);
    if (sanitizedPaid > 0) {
      final paymentId = 'pay_${_uuid.v4()}';
      final renewalNote = effectiveCycles > 1
          ? 'Plan renewal (${plan.name} × $effectiveCycles cycles)'
          : 'Plan renewal (${plan.name})';
      payment = Payment(
        id: paymentId,
        customerId: customer.id,
        planId: plan.id,
        planNameSnapshot: plan.name,
        amount: sanitizedPaid,
        method: method,
        timestamp: now,
        note: note.trim().isEmpty
            ? (renewOrSwitchPlan ? renewalNote : 'Dues payment')
            : note.trim(),
      );
      nextPaymentHistory.add(paymentId);
    }

    final updatedCustomer = customer.copyWith(
      activePlanId: nextPlanId,
      planStartDate: nextStart,
      planEndDate: nextEnd,
      balanceDue: nextBalance,
      planHistory: nextPlanHistory,
      paymentHistory: nextPaymentHistory,
    );

    await repo.recordPayment(
      updatedCustomer: updatedCustomer,
      payment: payment,
    );
  }

  Future<void> updateOperationalExpenses(double expenses) async {
    final repo = ref.read(cableRepositoryProvider);
    await repo.updateOperationalExpenses(expenses < 0 ? 0.0 : expenses);
  }

  /// Deletes a customer and all of their normalized payment records atomically.
  Future<void> deleteCustomer(String customerId) async {
    final repo = ref.read(cableRepositoryProvider);
    await repo.deleteCustomer(customerId);
  }
}

// ---------------------------------------------------------------------------
// Derived Reactive Selectors
// ---------------------------------------------------------------------------

final plansListProvider = Provider<List<Plan>>((ref) {
  final plans = ref.watch(cableStoreProvider).plansById.values.toList();
  plans.sort((a, b) => a.price.compareTo(b.price));
  return plans;
});

final customersListProvider = Provider<List<Customer>>((ref) {
  final customers =
      ref.watch(cableStoreProvider).customersById.values.toList();
  customers.sort(
    (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
  );
  return customers;
});

final paymentsListProvider = Provider<List<Payment>>((ref) {
  final payments = ref.watch(cableStoreProvider).paymentsById.values.toList();
  payments.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return payments;
});

final totalRevenueProvider = Provider<double>((ref) {
  final payments = ref.watch(cableStoreProvider).paymentsById.values;
  return payments.fold<double>(0.0, (sum, p) => sum + p.amount);
});

final netProfitLossProvider = Provider<double>((ref) {
  final revenue = ref.watch(totalRevenueProvider);
  final expenses = ref.watch(cableStoreProvider).settings.operationalExpenses;
  return revenue - expenses;
});

class MonthlyRevenuePoint {
  const MonthlyRevenuePoint({
    required this.month,
    required this.label,
    required this.total,
    required this.paymentCount,
  });

  final DateTime month;
  final String label;
  final double total;
  final int paymentCount;
}

/// Last 6 months (inclusive of current month) of historical collected revenue.
final monthlyRevenueProvider = Provider<List<MonthlyRevenuePoint>>((ref) {
  final payments = ref.watch(cableStoreProvider).paymentsById.values;
  final now = DateTime.now();
  const monthsToShow = 6;

  final buckets = <String, double>{};
  final counts = <String, int>{};
  final orderedMonths = <DateTime>[];

  for (int i = monthsToShow - 1; i >= 0; i--) {
    final m = DateTime(now.year, now.month - i, 1);
    final key = '${m.year}-${m.month}';
    orderedMonths.add(m);
    buckets[key] = 0.0;
    counts[key] = 0;
  }

  for (final payment in payments) {
    final key = '${payment.timestamp.year}-${payment.timestamp.month}';
    if (buckets.containsKey(key)) {
      buckets[key] = (buckets[key] ?? 0.0) + payment.amount;
      counts[key] = (counts[key] ?? 0) + 1;
    }
  }

  return orderedMonths.map((m) {
    final key = '${m.year}-${m.month}';
    return MonthlyRevenuePoint(
      month: m,
      label: formatMonthLabel(m),
      total: buckets[key] ?? 0.0,
      paymentCount: counts[key] ?? 0,
    );
  }).toList();
});

class PlanPerformance {
  const PlanPerformance({
    required this.plan,
    required this.activeSubscribers,
    required this.totalSubscribers,
    required this.totalRevenue,
  });

  final Plan plan;
  final int activeSubscribers;
  final int totalSubscribers;
  final double totalRevenue;
}

/// Ranks plans by active subscribers first, then total collected revenue.
final bestSellerPlansProvider = Provider<List<PlanPerformance>>((ref) {
  final state = ref.watch(cableStoreProvider);
  final now = DateTime.now();

  final activeCounts = <String, int>{};
  final totalCounts = <String, int>{};
  final revenueByPlan = <String, double>{};

  for (final customer in state.customersById.values) {
    totalCounts[customer.activePlanId] =
        (totalCounts[customer.activePlanId] ?? 0) + 1;
    if (!customer.isExpiredAt(now)) {
      activeCounts[customer.activePlanId] =
          (activeCounts[customer.activePlanId] ?? 0) + 1;
    }
  }

  for (final payment in state.paymentsById.values) {
    revenueByPlan[payment.planId] =
        (revenueByPlan[payment.planId] ?? 0.0) + payment.amount;
  }

  final list = state.plansById.values.map((plan) {
    return PlanPerformance(
      plan: plan,
      activeSubscribers: activeCounts[plan.id] ?? 0,
      totalSubscribers: totalCounts[plan.id] ?? 0,
      totalRevenue: revenueByPlan[plan.id] ?? 0.0,
    );
  }).toList();

  list.sort((a, b) {
    final subCompare = b.activeSubscribers.compareTo(a.activeSubscribers);
    if (subCompare != 0) return subCompare;
    final revCompare = b.totalRevenue.compareTo(a.totalRevenue);
    if (revCompare != 0) return revCompare;
    return a.plan.price.compareTo(b.plan.price);
  });

  return list;
});

final overdueCustomersProvider = Provider<List<Customer>>((ref) {
  final customers = ref.watch(customersListProvider);
  final overdue = customers.where((c) => c.isOverdue).toList();
  overdue.sort((a, b) => b.balanceDue.compareTo(a.balanceDue));
  return overdue;
});

final expiredCustomersProvider = Provider<List<Customer>>((ref) {
  final customers = ref.watch(customersListProvider);
  final now = DateTime.now();
  final expired = customers.where((c) => c.isExpiredAt(now)).toList();
  expired.sort((a, b) => a.planEndDate.compareTo(b.planEndDate));
  return expired;
});

/// Unique customers needing attention (overdue balance or expired plan).
final attentionCustomersProvider = Provider<List<Customer>>((ref) {
  final customers = ref.watch(customersListProvider);
  final now = DateTime.now();
  final list =
      customers.where((c) => c.isOverdue || c.isExpiredAt(now)).toList();
  list.sort((a, b) {
    final dueCompare = b.balanceDue.compareTo(a.balanceDue);
    if (dueCompare != 0) return dueCompare;
    return a.planEndDate.compareTo(b.planEndDate);
  });
  return list;
});

/// Resolves normalized [Payment] records for a specific customer, newest first.
final customerPaymentsProvider =
    Provider.family<List<Payment>, String>((ref, customerId) {
  final state = ref.watch(cableStoreProvider);
  final customer = state.customersById[customerId];
  if (customer == null) return const [];

  final payments = customer.paymentHistory
      .map((id) => state.paymentsById[id])
      .whereType<Payment>()
      .toList();
  payments.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return payments;
});
