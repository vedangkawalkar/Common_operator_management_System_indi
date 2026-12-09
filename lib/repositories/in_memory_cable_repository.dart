import 'dart:async';

import '../data/seed_data.dart';
import '../models/app_settings.dart';
import '../models/customer.dart';
import '../models/payment.dart';
import '../models/plan.dart';
import 'cable_repository.dart';

/// In-memory [CableRepository] used for automated tests and as a local preview
/// fallback before `flutterfire configure` generates `firebase_options.dart`.
class InMemoryCableRepository implements CableRepository {
  InMemoryCableRepository({SeedPayload? initialSeed}) {
    if (initialSeed != null) {
      for (final p in initialSeed.plans) {
        _plans[p.id] = p;
      }
      for (final c in initialSeed.customers) {
        _customers[c.id] = c;
      }
      for (final pay in initialSeed.payments) {
        _payments[pay.id] = pay;
      }
      _settings = initialSeed.settings;
    }
  }

  final Map<String, Plan> _plans = {};
  final Map<String, Customer> _customers = {};
  final Map<String, Payment> _payments = {};
  AppSettings _settings = const AppSettings();

  final _plansController = StreamController<List<Plan>>.broadcast();
  final _customersController = StreamController<List<Customer>>.broadcast();
  final _paymentsController = StreamController<List<Payment>>.broadcast();
  final _settingsController = StreamController<AppSettings>.broadcast();

  @override
  bool get isFirebaseBacked => false;

  Stream<T> _snapshotStream<T>(
    T Function() getCurrent,
    Stream<T> updates,
  ) {
    late final StreamController<T> sc;
    StreamSubscription<T>? sub;
    sc = StreamController<T>(
      onListen: () {
        sc.add(getCurrent());
        sub = updates.listen(
          sc.add,
          onError: sc.addError,
        );
      },
      onCancel: () => sub?.cancel(),
    );
    return sc.stream;
  }

  void _emitAll() {
    if (!_plansController.isClosed) {
      _plansController.add(_plans.values.toList());
    }
    if (!_customersController.isClosed) {
      _customersController.add(_customers.values.toList());
    }
    if (!_paymentsController.isClosed) {
      _paymentsController.add(_payments.values.toList());
    }
    if (!_settingsController.isClosed) {
      _settingsController.add(_settings);
    }
  }

  @override
  Stream<List<Plan>> watchPlans() =>
      _snapshotStream(() => _plans.values.toList(), _plansController.stream);

  @override
  Stream<List<Customer>> watchCustomers() => _snapshotStream(
        () => _customers.values.toList(),
        _customersController.stream,
      );

  @override
  Stream<List<Payment>> watchPayments() => _snapshotStream(
        () => _payments.values.toList(),
        _paymentsController.stream,
      );

  @override
  Stream<AppSettings> watchSettings() =>
      _snapshotStream(() => _settings, _settingsController.stream);

  @override
  Future<void> seedInitialDataIfNeeded() async {
    if (_settings.seeded || _plans.isNotEmpty) {
      _settings = _settings.copyWith(seeded: true);
      _emitAll();
      return;
    }
    final seed = buildRealisticSeedData();
    for (final plan in seed.plans) {
      _plans[plan.id] = plan;
    }
    for (final customer in seed.customers) {
      _customers[customer.id] = customer;
    }
    for (final payment in seed.payments) {
      _payments[payment.id] = payment;
    }
    _settings = seed.settings;
    _emitAll();
  }

  @override
  Future<void> addPlan(Plan plan) async {
    _plans[plan.id] = plan;
    _plansController.add(_plans.values.toList());
  }

  @override
  Future<void> updatePlan(Plan plan) async {
    _plans[plan.id] = plan;
    _plansController.add(_plans.values.toList());
  }

  @override
  Future<void> addCustomerWithInitialPayment({
    required Customer customer,
    Payment? initialPayment,
  }) async {
    _customers[customer.id] = customer;
    if (initialPayment != null) {
      _payments[initialPayment.id] = initialPayment;
    }
    _emitAll();
  }

  @override
  Future<void> recordPayment({
    required Customer updatedCustomer,
    Payment? payment,
  }) async {
    _customers[updatedCustomer.id] = updatedCustomer;
    if (payment != null) {
      _payments[payment.id] = payment;
    }
    _emitAll();
  }

  @override
  Future<void> deleteCustomer(String customerId) async {
    _customers.remove(customerId);
    _payments.removeWhere((_, p) => p.customerId == customerId);
    _emitAll();
  }

  @override
  Future<void> updateOperationalExpenses(double operationalExpenses) async {
    _settings = _settings.copyWith(operationalExpenses: operationalExpenses);
    _settingsController.add(_settings);
  }

  @override
  void dispose() {
    _plansController.close();
    _customersController.close();
    _paymentsController.close();
    _settingsController.close();
  }
}
