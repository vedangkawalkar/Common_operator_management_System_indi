import 'dart:io';

import 'package:coms_cable/models/payment.dart';
import 'package:coms_cable/repositories/in_memory_cable_repository.dart';
import 'package:coms_cable/services/export_service.dart';
import 'package:coms_cable/services/plan_attachment_service.dart';
import 'package:coms_cable/state/cable_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ProviderContainer> _createTestContainer() async {
  final repo = InMemoryCableRepository();
  final container = ProviderContainer(
    overrides: [
      cableRepositoryProvider.overrideWithValue(repo),
    ],
  );

  // Trigger build and wait until initial streams + seed settle.
  container.read(cableStoreProvider);
  for (int i = 0; i < 20; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (!container.read(cableStoreProvider).isLoading) break;
  }
  return container;
}

void main() {
  group('Normalized Cable Store & Business Logic', () {
    test('seeds realistic sample data on first launch idempotently', () async {
      final container = await _createTestContainer();
      addTearDown(container.dispose);

      final state = container.read(cableStoreProvider);
      expect(state.isLoading, isFalse);
      expect(state.plansById.length, 4);
      expect(state.customersById.length, 8);
      expect(state.paymentsById.length, greaterThanOrEqualTo(20));
      expect(state.settings.seeded, isTrue);

      final initialPaymentCount = state.paymentsById.length;
      await container.read(cableRepositoryProvider).seedInitialDataIfNeeded();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        container.read(cableStoreProvider).paymentsById.length,
        initialPaymentCount,
      );
    });

    test('adding customer with manual underpayment & overpayment updates balance',
        () async {
      final container = await _createTestContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cableStoreProvider.notifier);
      final initialRevenue = container.read(totalRevenueProvider);

      // Underpayment: Family Value HD is 349, pay 200 -> 149 overdue.
      final underpaid = await notifier.addCustomer(
        name: 'Test Underpaid',
        phoneOrStbId: '9800000001 / STB-9001',
        planId: 'plan_family',
        method: PaymentMethod.cash,
        amountPaid: 200,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final storedUnderpaid =
          container.read(cableStoreProvider).customersById[underpaid.id]!;
      expect(storedUnderpaid.balanceDue, closeTo(149, 0.01));
      expect(storedUnderpaid.isOverdue, isTrue);
      expect(storedUnderpaid.planHistory.length, 1);
      expect(storedUnderpaid.paymentHistory.length, 1);

      // Overpayment: Basic Starter is 199, pay 500 -> -301 overpaid credit.
      final overpaid = await notifier.addCustomer(
        name: 'Test Overpaid',
        phoneOrStbId: '9800000002 / STB-9002',
        planId: 'plan_basic',
        method: PaymentMethod.upi,
        amountPaid: 500,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final storedOverpaid =
          container.read(cableStoreProvider).customersById[overpaid.id]!;
      expect(storedOverpaid.balanceDue, closeTo(-301, 0.01));
      expect(storedOverpaid.isOverpaid, isTrue);

      // Revenue increases by 200 + 500 = 700.
      expect(
        container.read(totalRevenueProvider),
        closeTo(initialRevenue + 700, 0.01),
      );
    });

    test('recording dues payment settles balance & updates profit/loss',
        () async {
      final container = await _createTestContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cableStoreProvider.notifier);
      final priyaBefore =
          container.read(cableStoreProvider).customersById['cust_priya']!;
      expect(priyaBefore.balanceDue, closeTo(199, 0.01));

      final revBefore = container.read(totalRevenueProvider);
      await notifier.recordPayment(
        customerId: 'cust_priya',
        planId: priyaBefore.activePlanId,
        method: PaymentMethod.upi,
        amountPaid: 199,
        renewOrSwitchPlan: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final priyaAfter =
          container.read(cableStoreProvider).customersById['cust_priya']!;
      expect(priyaAfter.balanceDue, closeTo(0, 0.01));
      expect(priyaAfter.isOverdue, isFalse);
      expect(
        priyaAfter.paymentHistory.length,
        priyaBefore.paymentHistory.length + 1,
      );
      expect(
        container.read(totalRevenueProvider),
        closeTo(revBefore + 199, 0.01),
      );

      // Updating expenses updates net profit/loss immediately.
      await notifier.updateOperationalExpenses(5000);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        container.read(netProfitLossProvider),
        closeTo(container.read(totalRevenueProvider) - 5000, 0.01),
      );
    });

    test('editing plan price updates future renewals without corrupting history',
        () async {
      final container = await _createTestContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cableStoreProvider.notifier);
      final oldPayments = container.read(paymentsListProvider);
      final rajeshBefore =
          container.read(cableStoreProvider).customersById['cust_rajesh']!;
      final oldHistoryPrice = rajeshBefore.planHistory.last.priceSnapshot;

      final familyPlan =
          container.read(cableStoreProvider).plansById['plan_family']!;
      await notifier.updatePlan(familyPlan.copyWith(price: 399));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Past payment records and plan history snapshots remain untouched.
      final paymentsAfterEdit = container.read(paymentsListProvider);
      expect(
        paymentsAfterEdit.fold<double>(0, (s, p) => s + p.amount),
        closeTo(oldPayments.fold<double>(0, (s, p) => s + p.amount), 0.01),
      );
      final rajeshAfterEdit =
          container.read(cableStoreProvider).customersById['cust_rajesh']!;
      expect(rajeshAfterEdit.planHistory.last.priceSnapshot, oldHistoryPrice);

      // Future renewal uses new plan price (399).
      await notifier.recordPayment(
        customerId: 'cust_rajesh',
        planId: 'plan_family',
        method: PaymentMethod.upi,
        amountPaid: 399,
        renewOrSwitchPlan: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final rajeshRenewed =
          container.read(cableStoreProvider).customersById['cust_rajesh']!;
      expect(rajeshRenewed.balanceDue, closeTo(0, 0.01));
      expect(rajeshRenewed.planHistory.last.priceSnapshot, 399);
    });

    test('deleting a customer removes customer and associated payments atomically',
        () async {
      final container = await _createTestContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cableStoreProvider.notifier);
      final priya =
          container.read(cableStoreProvider).customersById['cust_priya']!;
      final priyaPaymentsTotal = container
          .read(customerPaymentsProvider('cust_priya'))
          .fold<double>(0, (s, p) => s + p.amount);
      final revBefore = container.read(totalRevenueProvider);

      await notifier.deleteCustomer(priya.id);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final stateAfter = container.read(cableStoreProvider);
      expect(stateAfter.customersById.containsKey('cust_priya'), isFalse);
      expect(
        stateAfter.paymentsById.values.any((p) => p.customerId == 'cust_priya'),
        isFalse,
      );
      expect(
        container.read(totalRevenueProvider),
        closeTo(revBefore - priyaPaymentsTotal, 0.01),
      );
    });

    test('exports valid Excel (.xlsx) and PDF (.pdf) report bytes', () async {
      final container = await _createTestContainer();
      addTearDown(container.dispose);

      final store = container.read(cableStoreProvider);
      final report = OperatorReportData(
        generatedAt: DateTime.now(),
        plans: container.read(plansListProvider),
        customers: container.read(customersListProvider),
        payments: container.read(paymentsListProvider),
        plansById: store.plansById,
        customersById: store.customersById,
        bestSellers: container.read(bestSellerPlansProvider),
        totalRevenue: container.read(totalRevenueProvider),
        operationalExpenses: store.settings.operationalExpenses,
        netProfitLoss: container.read(netProfitLossProvider),
      );

      final xlsxBytes = ExportService.generateExcelBytes(report);
      expect(xlsxBytes.length, greaterThan(100));
      // XLSX files are ZIP archives starting with "PK".
      expect(xlsxBytes[0], 0x50);
      expect(xlsxBytes[1], 0x4B);

      final pdfBytes = await ExportService.generatePdfBytes(report);
      expect(pdfBytes.length, greaterThan(100));
      // PDF files start with "%PDF-".
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });

    test('local plan attachment repository saves, loads, and removes files',
        () async {
      final tempRoot = await Directory.systemTemp.createTemp('coms_att_test_');
      addTearDown(() async {
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final sourceFile = File('${tempRoot.path}${Platform.pathSeparator}brochure.pdf');
      await sourceFile.writeAsBytes([0x25, 0x50, 0x44, 0x46]);

      final repo = LocalPlanAttachmentRepository(
        rootDirProvider: () async => tempRoot,
      );

      final saved = await repo.saveAttachment(
        planId: 'plan_family',
        sourcePath: sourceFile.path,
        fileName: 'brochure.pdf',
        type: PlanAttachmentType.pdf,
      );
      expect(saved.isPdf, isTrue);
      expect(await File(saved.filePath).exists(), isTrue);

      final loaded = await repo.loadAll();
      expect(loaded['plan_family']?.fileName, 'brochure.pdf');

      await repo.removeAttachment('plan_family');
      final afterRemove = await repo.loadAll();
      expect(afterRemove.containsKey('plan_family'), isFalse);
      expect(await File(saved.filePath).exists(), isFalse);
    });

    test('multi-cycle addCustomer and recordPayment calculate days and amount',
        () async {
      final container = await _createTestContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cableStoreProvider.notifier);
      final start = DateTime(2026, 12, 1);

      // 3 cycles of Family Value HD (349 * 3 = 1047, 30 * 3 = 90 days).
      final multiCust = await notifier.addCustomer(
        name: 'Multi Cycle User',
        phoneOrStbId: '9800012345 / STB-5555',
        planId: 'plan_family',
        method: PaymentMethod.upi,
        amountPaid: 1047,
        cycles: 3,
        startDate: start,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final stored =
          container.read(cableStoreProvider).customersById[multiCust.id]!;
      expect(stored.balanceDue, closeTo(0, 0.01));
      expect(stored.planEndDate.difference(stored.planStartDate).inDays, 90);
      expect(stored.planHistory.last.priceSnapshot, closeTo(1047, 0.01));
      expect(stored.planHistory.last.billingCycleDaysSnapshot, 90);

      // Renew for 2 more cycles on Basic Starter (199 * 2 = 398, 60 days) paying 300 -> 98 due.
      final now = DateTime(2026, 12, 8);
      await notifier.recordPayment(
        customerId: stored.id,
        planId: 'plan_basic',
        method: PaymentMethod.cash,
        amountPaid: 300,
        renewOrSwitchPlan: true,
        cycles: 2,
        timestamp: now,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final renewed =
          container.read(cableStoreProvider).customersById[stored.id]!;
      expect(renewed.balanceDue, closeTo(98, 0.01));
      expect(renewed.planEndDate.difference(renewed.planStartDate).inDays, 60);
      expect(renewed.planHistory.last.priceSnapshot, closeTo(398, 0.01));
      expect(renewed.planHistory.last.billingCycleDaysSnapshot, 60);
    });
  });
}
