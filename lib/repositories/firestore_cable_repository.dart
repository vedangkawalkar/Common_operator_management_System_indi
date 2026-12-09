import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/seed_data.dart';
import '../models/app_settings.dart';
import '../models/customer.dart';
import '../models/payment.dart';
import '../models/plan.dart';
import 'cable_repository.dart';

/// Cloud Firestore implementation of [CableRepository].
/// Uses normalized top-level collections (`plans`, `customers`, `payments`,
/// and `settings/operator`) with atomic batches/transactions so all screens stay
/// synchronized across updates.
class FirestoreCableRepository implements CableRepository {
  FirestoreCableRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _plansRef =>
      _db.collection('plans');
  CollectionReference<Map<String, dynamic>> get _customersRef =>
      _db.collection('customers');
  CollectionReference<Map<String, dynamic>> get _paymentsRef =>
      _db.collection('payments');
  DocumentReference<Map<String, dynamic>> get _settingsDoc =>
      _db.collection('settings').doc('operator');

  @override
  bool get isFirebaseBacked => true;

  @override
  Stream<List<Plan>> watchPlans() {
    return _plansRef.snapshots().map(
          (snap) => snap.docs
              .map((doc) => Plan.fromMap(doc.data(), id: doc.id))
              .toList(),
        );
  }

  @override
  Stream<List<Customer>> watchCustomers() {
    return _customersRef.snapshots().map(
          (snap) => snap.docs
              .map((doc) => Customer.fromMap(doc.data(), id: doc.id))
              .toList(),
        );
  }

  @override
  Stream<List<Payment>> watchPayments() {
    return _paymentsRef.snapshots().map(
          (snap) => snap.docs
              .map((doc) => Payment.fromMap(doc.data(), id: doc.id))
              .toList(),
        );
  }

  @override
  Stream<AppSettings> watchSettings() {
    return _settingsDoc.snapshots().map(
          (doc) => AppSettings.fromMap(doc.data()),
        );
  }

  @override
  Future<void> seedInitialDataIfNeeded() async {
    final settingsSnapshot = await _settingsDoc.get();
    final currentSettings = AppSettings.fromMap(settingsSnapshot.data());
    if (currentSettings.seeded) return;

    // Also guard against existing plans if settings doc was manually deleted.
    final existingPlans = await _plansRef.limit(1).get();
    if (existingPlans.docs.isNotEmpty) {
      await _settingsDoc.set(
        currentSettings.copyWith(seeded: true).toMap(),
        SetOptions(merge: true),
      );
      return;
    }

    final seed = buildRealisticSeedData();
    final batch = _db.batch();

    for (final plan in seed.plans) {
      batch.set(_plansRef.doc(plan.id), plan.toMap());
    }
    for (final customer in seed.customers) {
      batch.set(_customersRef.doc(customer.id), customer.toMap());
    }
    for (final payment in seed.payments) {
      batch.set(_paymentsRef.doc(payment.id), payment.toMap());
    }
    batch.set(_settingsDoc, seed.settings.toMap());

    await batch.commit();
  }

  @override
  Future<void> addPlan(Plan plan) async {
    await _plansRef.doc(plan.id).set(plan.toMap());
  }

  @override
  Future<void> updatePlan(Plan plan) async {
    await _plansRef.doc(plan.id).set(plan.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> addCustomerWithInitialPayment({
    required Customer customer,
    Payment? initialPayment,
  }) async {
    final batch = _db.batch();
    batch.set(_customersRef.doc(customer.id), customer.toMap());
    if (initialPayment != null) {
      batch.set(_paymentsRef.doc(initialPayment.id), initialPayment.toMap());
    }
    await batch.commit();
  }

  @override
  Future<void> recordPayment({
    required Customer updatedCustomer,
    Payment? payment,
  }) async {
    final batch = _db.batch();
    batch.set(
      _customersRef.doc(updatedCustomer.id),
      updatedCustomer.toMap(),
      SetOptions(merge: true),
    );
    if (payment != null) {
      batch.set(_paymentsRef.doc(payment.id), payment.toMap());
    }
    await batch.commit();
  }

  @override
  Future<void> deleteCustomer(String customerId) async {
    final paymentsSnap = await _paymentsRef
        .where('customerId', isEqualTo: customerId)
        .get();
    final batch = _db.batch();
    for (final doc in paymentsSnap.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_customersRef.doc(customerId));
    await batch.commit();
  }

  @override
  Future<void> updateOperationalExpenses(double operationalExpenses) async {
    await _settingsDoc.set(
      {'operationalExpenses': operationalExpenses},
      SetOptions(merge: true),
    );
  }

  @override
  void dispose() {}
}
