import '../models/app_settings.dart';
import '../models/customer.dart';
import '../models/payment.dart';
import '../models/plan.dart';

/// Single normalized persistence contract for the cable operator app.
/// Implemented by [FirestoreCableRepository] in production and
/// [InMemoryCableRepository] for local tests / pre-configuration preview.
abstract class CableRepository {
  bool get isFirebaseBacked;

  Stream<List<Plan>> watchPlans();
  Stream<List<Customer>> watchCustomers();
  Stream<List<Payment>> watchPayments();
  Stream<AppSettings> watchSettings();

  Future<void> seedInitialDataIfNeeded();

  Future<void> addPlan(Plan plan);
  Future<void> updatePlan(Plan plan);

  Future<void> addCustomerWithInitialPayment({
    required Customer customer,
    Payment? initialPayment,
  });

  Future<void> recordPayment({
    required Customer updatedCustomer,
    Payment? payment,
  });

  Future<void> deleteCustomer(String customerId);

  Future<void> updateOperationalExpenses(double operationalExpenses);

  void dispose() {}
}
