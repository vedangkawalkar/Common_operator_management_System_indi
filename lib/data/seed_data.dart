import '../models/app_settings.dart';
import '../models/customer.dart';
import '../models/payment.dart';
import '../models/plan.dart';

class SeedPayload {
  const SeedPayload({
    required this.plans,
    required this.customers,
    required this.payments,
    required this.settings,
  });

  final List<Plan> plans;
  final List<Customer> customers;
  final List<Payment> payments;
  final AppSettings settings;
}

/// Generates realistic sample cable operator data anchored to [now].
SeedPayload buildRealisticSeedData([DateTime? anchor]) {
  final now = anchor ?? DateTime.now();

  DateTime monthsAgo(int months, int day, [int hour = 11]) {
    final targetMonth = DateTime(now.year, now.month - months, 1);
    final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    final clampedDay = day > lastDay ? lastDay : day;
    return DateTime(targetMonth.year, targetMonth.month, clampedDay, hour, 30);
  }

  const basic = Plan(
    id: 'plan_basic',
    name: 'Basic Starter',
    hdChannelsCount: 0,
    nonHdChannelsCount: 120,
    price: 199,
    billingCycleDays: 30,
  );
  const family = Plan(
    id: 'plan_family',
    name: 'Family Value HD',
    hdChannelsCount: 25,
    nonHdChannelsCount: 165,
    price: 349,
    billingCycleDays: 30,
  );
  const sports = Plan(
    id: 'plan_sports',
    name: 'Sports & Cinema HD',
    hdChannelsCount: 52,
    nonHdChannelsCount: 210,
    price: 499,
    billingCycleDays: 30,
  );
  const ultra = Plan(
    id: 'plan_ultra',
    name: 'All-In-One Ultra HD',
    hdChannelsCount: 85,
    nonHdChannelsCount: 260,
    price: 699,
    billingCycleDays: 30,
  );

  final plans = [basic, family, sports, ultra];
  final payments = <Payment>[];
  final customers = <Customer>[];

  void addCustomerWithCycle({
    required String id,
    required String name,
    required String phoneOrStbId,
    required Plan activePlan,
    required DateTime startDate,
    required double balanceDue,
    required List<PlanHistoryEntry> planHistory,
    required List<Payment> customerPayments,
  }) {
    payments.addAll(customerPayments);
    customers.add(
      Customer(
        id: id,
        name: name,
        phoneOrStbId: phoneOrStbId,
        activePlanId: activePlan.id,
        planStartDate: startDate,
        planEndDate: startDate.add(Duration(days: activePlan.billingCycleDays)),
        balanceDue: balanceDue,
        planHistory: planHistory,
        paymentHistory: customerPayments.map((p) => p.id).toList(),
      ),
    );
  }

  // 1. Rajesh Sharma - Active, settled, long-time Family HD subscriber
  final rStart1 = monthsAgo(3, 5);
  final rStart2 = monthsAgo(2, 5);
  final rStart3 = monthsAgo(1, 5);
  final rStart4 = now.subtract(const Duration(days: 8));
  addCustomerWithCycle(
    id: 'cust_rajesh',
    name: 'Rajesh Sharma',
    phoneOrStbId: '9820411290 / STB-1042',
    activePlan: family,
    startDate: rStart4,
    balanceDue: 0,
    planHistory: [
      PlanHistoryEntry(
        planId: basic.id,
        planNameSnapshot: basic.name,
        priceSnapshot: basic.price,
        billingCycleDaysSnapshot: basic.billingCycleDays,
        startDate: rStart1,
        endDate: rStart1.add(const Duration(days: 30)),
        assignedAt: rStart1,
      ),
      PlanHistoryEntry(
        planId: family.id,
        planNameSnapshot: family.name,
        priceSnapshot: family.price,
        billingCycleDaysSnapshot: family.billingCycleDays,
        startDate: rStart2,
        endDate: rStart2.add(const Duration(days: 30)),
        assignedAt: rStart2,
      ),
      PlanHistoryEntry(
        planId: family.id,
        planNameSnapshot: family.name,
        priceSnapshot: family.price,
        billingCycleDaysSnapshot: family.billingCycleDays,
        startDate: rStart3,
        endDate: rStart3.add(const Duration(days: 30)),
        assignedAt: rStart3,
      ),
      PlanHistoryEntry(
        planId: family.id,
        planNameSnapshot: family.name,
        priceSnapshot: family.price,
        billingCycleDaysSnapshot: family.billingCycleDays,
        startDate: rStart4,
        endDate: rStart4.add(const Duration(days: 30)),
        assignedAt: rStart4,
      ),
    ],
    customerPayments: [
      Payment(
        id: 'pay_seed_01',
        customerId: 'cust_rajesh',
        planId: basic.id,
        planNameSnapshot: basic.name,
        amount: 199,
        method: PaymentMethod.cash,
        timestamp: rStart1,
        note: 'Initial activation',
      ),
      Payment(
        id: 'pay_seed_02',
        customerId: 'cust_rajesh',
        planId: family.id,
        planNameSnapshot: family.name,
        amount: 349,
        method: PaymentMethod.upi,
        timestamp: rStart2,
        note: 'Upgraded to Family Value HD',
      ),
      Payment(
        id: 'pay_seed_03',
        customerId: 'cust_rajesh',
        planId: family.id,
        planNameSnapshot: family.name,
        amount: 349,
        method: PaymentMethod.upi,
        timestamp: rStart3,
        note: 'Monthly renewal',
      ),
      Payment(
        id: 'pay_seed_04',
        customerId: 'cust_rajesh',
        planId: family.id,
        planNameSnapshot: family.name,
        amount: 349,
        method: PaymentMethod.upi,
        timestamp: rStart4,
        note: 'Monthly renewal',
      ),
    ],
  );

  // 2. Priya Nair - Overdue (partial payment on Sports HD)
  final pStart1 = monthsAgo(4, 12);
  final pStart2 = monthsAgo(2, 12);
  final pStart3 = now.subtract(const Duration(days: 10));
  addCustomerWithCycle(
    id: 'cust_priya',
    name: 'Priya Nair',
    phoneOrStbId: '9845022318 / STB-1088',
    activePlan: sports,
    startDate: pStart3,
    balanceDue: 199,
    planHistory: [
      PlanHistoryEntry(
        planId: sports.id,
        planNameSnapshot: sports.name,
        priceSnapshot: sports.price,
        billingCycleDaysSnapshot: sports.billingCycleDays,
        startDate: pStart1,
        endDate: pStart1.add(const Duration(days: 30)),
        assignedAt: pStart1,
      ),
      PlanHistoryEntry(
        planId: sports.id,
        planNameSnapshot: sports.name,
        priceSnapshot: sports.price,
        billingCycleDaysSnapshot: sports.billingCycleDays,
        startDate: pStart2,
        endDate: pStart2.add(const Duration(days: 30)),
        assignedAt: pStart2,
      ),
      PlanHistoryEntry(
        planId: sports.id,
        planNameSnapshot: sports.name,
        priceSnapshot: sports.price,
        billingCycleDaysSnapshot: sports.billingCycleDays,
        startDate: pStart3,
        endDate: pStart3.add(const Duration(days: 30)),
        assignedAt: pStart3,
      ),
    ],
    customerPayments: [
      Payment(
        id: 'pay_seed_05',
        customerId: 'cust_priya',
        planId: sports.id,
        planNameSnapshot: sports.name,
        amount: 499,
        method: PaymentMethod.upi,
        timestamp: pStart1,
        note: 'Full payment',
      ),
      Payment(
        id: 'pay_seed_06',
        customerId: 'cust_priya',
        planId: sports.id,
        planNameSnapshot: sports.name,
        amount: 499,
        method: PaymentMethod.cash,
        timestamp: pStart2,
        note: 'Doorstep cash collection',
      ),
      Payment(
        id: 'pay_seed_07',
        customerId: 'cust_priya',
        planId: sports.id,
        planNameSnapshot: sports.name,
        amount: 300,
        method: PaymentMethod.cash,
        timestamp: pStart3,
        note: 'Partial payment; balance ₹199 pending',
      ),
    ],
  );

  // 3. Amit Verma - Overpaid / Advance Credit on Ultra HD
  final aStart1 = monthsAgo(5, 18);
  final aStart2 = monthsAgo(3, 18);
  final aStart3 = monthsAgo(1, 18);
  final aStart4 = now.subtract(const Duration(days: 5));
  addCustomerWithCycle(
    id: 'cust_amit',
    name: 'Amit Verma',
    phoneOrStbId: '9911800452 / STB-1103',
    activePlan: ultra,
    startDate: aStart4,
    balanceDue: -301, // Paid 1000 against 699
    planHistory: [
      PlanHistoryEntry(
        planId: ultra.id,
        planNameSnapshot: ultra.name,
        priceSnapshot: ultra.price,
        billingCycleDaysSnapshot: ultra.billingCycleDays,
        startDate: aStart1,
        endDate: aStart1.add(const Duration(days: 30)),
        assignedAt: aStart1,
      ),
      PlanHistoryEntry(
        planId: ultra.id,
        planNameSnapshot: ultra.name,
        priceSnapshot: ultra.price,
        billingCycleDaysSnapshot: ultra.billingCycleDays,
        startDate: aStart2,
        endDate: aStart2.add(const Duration(days: 30)),
        assignedAt: aStart2,
      ),
      PlanHistoryEntry(
        planId: ultra.id,
        planNameSnapshot: ultra.name,
        priceSnapshot: ultra.price,
        billingCycleDaysSnapshot: ultra.billingCycleDays,
        startDate: aStart3,
        endDate: aStart3.add(const Duration(days: 30)),
        assignedAt: aStart3,
      ),
      PlanHistoryEntry(
        planId: ultra.id,
        planNameSnapshot: ultra.name,
        priceSnapshot: ultra.price,
        billingCycleDaysSnapshot: ultra.billingCycleDays,
        startDate: aStart4,
        endDate: aStart4.add(const Duration(days: 30)),
        assignedAt: aStart4,
      ),
    ],
    customerPayments: [
      Payment(
        id: 'pay_seed_08',
        customerId: 'cust_amit',
        planId: ultra.id,
        planNameSnapshot: ultra.name,
        amount: 699,
        method: PaymentMethod.upi,
        timestamp: aStart1,
        note: 'Initial Ultra HD plan',
      ),
      Payment(
        id: 'pay_seed_09',
        customerId: 'cust_amit',
        planId: ultra.id,
        planNameSnapshot: ultra.name,
        amount: 699,
        method: PaymentMethod.upi,
        timestamp: aStart2,
        note: 'UPI auto-transfer',
      ),
      Payment(
        id: 'pay_seed_10',
        customerId: 'cust_amit',
        planId: ultra.id,
        planNameSnapshot: ultra.name,
        amount: 699,
        method: PaymentMethod.upi,
        timestamp: aStart3,
        note: 'Renewal',
      ),
      Payment(
        id: 'pay_seed_11',
        customerId: 'cust_amit',
        planId: ultra.id,
        planNameSnapshot: ultra.name,
        amount: 1000,
        method: PaymentMethod.cash,
        timestamp: aStart4,
        note: 'Paid ₹1,000 advance; ₹301 credit carried forward',
      ),
    ],
  );

  // 4. Sunita Kulkarni - Expired plan (ended 4 days ago), settled last cycle
  final sStart1 = monthsAgo(4, 20);
  final sStart2 = now.subtract(const Duration(days: 34));
  addCustomerWithCycle(
    id: 'cust_sunita',
    name: 'Sunita Kulkarni',
    phoneOrStbId: '9765432109 / STB-1019',
    activePlan: family,
    startDate: sStart2,
    balanceDue: 0,
    planHistory: [
      PlanHistoryEntry(
        planId: family.id,
        planNameSnapshot: family.name,
        priceSnapshot: family.price,
        billingCycleDaysSnapshot: family.billingCycleDays,
        startDate: sStart1,
        endDate: sStart1.add(const Duration(days: 30)),
        assignedAt: sStart1,
      ),
      PlanHistoryEntry(
        planId: family.id,
        planNameSnapshot: family.name,
        priceSnapshot: family.price,
        billingCycleDaysSnapshot: family.billingCycleDays,
        startDate: sStart2,
        endDate: sStart2.add(const Duration(days: 30)),
        assignedAt: sStart2,
      ),
    ],
    customerPayments: [
      Payment(
        id: 'pay_seed_12',
        customerId: 'cust_sunita',
        planId: family.id,
        planNameSnapshot: family.name,
        amount: 349,
        method: PaymentMethod.cash,
        timestamp: sStart1,
        note: 'Monthly collection',
      ),
      Payment(
        id: 'pay_seed_13',
        customerId: 'cust_sunita',
        planId: family.id,
        planNameSnapshot: family.name,
        amount: 349,
        method: PaymentMethod.cash,
        timestamp: sStart2,
        note: 'Monthly renewal',
      ),
    ],
  );

  // 5. Vikram Patel - Both Overdue AND Expired
  final vStart1 = monthsAgo(5, 8);
  final vStart2 = now.subtract(const Duration(days: 37));
  addCustomerWithCycle(
    id: 'cust_vikram',
    name: 'Vikram Patel',
    phoneOrStbId: '9898123456 / STB-1154',
    activePlan: sports,
    startDate: vStart2,
    balanceDue: 249,
    planHistory: [
      PlanHistoryEntry(
        planId: sports.id,
        planNameSnapshot: sports.name,
        priceSnapshot: sports.price,
        billingCycleDaysSnapshot: sports.billingCycleDays,
        startDate: vStart1,
        endDate: vStart1.add(const Duration(days: 30)),
        assignedAt: vStart1,
      ),
      PlanHistoryEntry(
        planId: sports.id,
        planNameSnapshot: sports.name,
        priceSnapshot: sports.price,
        billingCycleDaysSnapshot: sports.billingCycleDays,
        startDate: vStart2,
        endDate: vStart2.add(const Duration(days: 30)),
        assignedAt: vStart2,
      ),
    ],
    customerPayments: [
      Payment(
        id: 'pay_seed_14',
        customerId: 'cust_vikram',
        planId: sports.id,
        planNameSnapshot: sports.name,
        amount: 499,
        method: PaymentMethod.upi,
        timestamp: vStart1,
        note: 'Initial Sports HD',
      ),
      Payment(
        id: 'pay_seed_15',
        customerId: 'cust_vikram',
        planId: sports.id,
        planNameSnapshot: sports.name,
        amount: 250,
        method: PaymentMethod.cash,
        timestamp: vStart2,
        note: 'Half paid; ₹249 due',
      ),
    ],
  );

  // 6. Meena Deshmukh - Active on Basic Starter
  final mStart1 = monthsAgo(2, 15);
  final mStart2 = now.subtract(const Duration(days: 12));
  addCustomerWithCycle(
    id: 'cust_meena',
    name: 'Meena Deshmukh',
    phoneOrStbId: '9822334455 / STB-1067',
    activePlan: basic,
    startDate: mStart2,
    balanceDue: 0,
    planHistory: [
      PlanHistoryEntry(
        planId: basic.id,
        planNameSnapshot: basic.name,
        priceSnapshot: basic.price,
        billingCycleDaysSnapshot: basic.billingCycleDays,
        startDate: mStart1,
        endDate: mStart1.add(const Duration(days: 30)),
        assignedAt: mStart1,
      ),
      PlanHistoryEntry(
        planId: basic.id,
        planNameSnapshot: basic.name,
        priceSnapshot: basic.price,
        billingCycleDaysSnapshot: basic.billingCycleDays,
        startDate: mStart2,
        endDate: mStart2.add(const Duration(days: 30)),
        assignedAt: mStart2,
      ),
    ],
    customerPayments: [
      Payment(
        id: 'pay_seed_16',
        customerId: 'cust_meena',
        planId: basic.id,
        planNameSnapshot: basic.name,
        amount: 199,
        method: PaymentMethod.cash,
        timestamp: mStart1,
        note: 'Cash collected',
      ),
      Payment(
        id: 'pay_seed_17',
        customerId: 'cust_meena',
        planId: basic.id,
        planNameSnapshot: basic.name,
        amount: 199,
        method: PaymentMethod.upi,
        timestamp: mStart2,
        note: 'GPay renewal',
      ),
    ],
  );

  // 7. Arjun Reddy - Active on Family Value HD
  final arStart1 = monthsAgo(1, 2);
  final arStart2 = now.subtract(const Duration(days: 3));
  addCustomerWithCycle(
    id: 'cust_arjun',
    name: 'Arjun Reddy',
    phoneOrStbId: '9000112233 / STB-1189',
    activePlan: family,
    startDate: arStart2,
    balanceDue: 0,
    planHistory: [
      PlanHistoryEntry(
        planId: family.id,
        planNameSnapshot: family.name,
        priceSnapshot: family.price,
        billingCycleDaysSnapshot: family.billingCycleDays,
        startDate: arStart1,
        endDate: arStart1.add(const Duration(days: 30)),
        assignedAt: arStart1,
      ),
      PlanHistoryEntry(
        planId: family.id,
        planNameSnapshot: family.name,
        priceSnapshot: family.price,
        billingCycleDaysSnapshot: family.billingCycleDays,
        startDate: arStart2,
        endDate: arStart2.add(const Duration(days: 30)),
        assignedAt: arStart2,
      ),
    ],
    customerPayments: [
      Payment(
        id: 'pay_seed_18',
        customerId: 'cust_arjun',
        planId: family.id,
        planNameSnapshot: family.name,
        amount: 349,
        method: PaymentMethod.upi,
        timestamp: arStart1,
        note: 'New STB installation',
      ),
      Payment(
        id: 'pay_seed_19',
        customerId: 'cust_arjun',
        planId: family.id,
        planNameSnapshot: family.name,
        amount: 349,
        method: PaymentMethod.upi,
        timestamp: arStart2,
        note: 'Renewal via UPI',
      ),
    ],
  );

  // 8. Kavita Joshi - Overdue on Sports & Cinema HD
  final kStart1 = monthsAgo(3, 22);
  final kStart2 = now.subtract(const Duration(days: 6));
  addCustomerWithCycle(
    id: 'cust_kavita',
    name: 'Kavita Joshi',
    phoneOrStbId: '9819223344 / STB-1210',
    activePlan: sports,
    startDate: kStart2,
    balanceDue: 149,
    planHistory: [
      PlanHistoryEntry(
        planId: sports.id,
        planNameSnapshot: sports.name,
        priceSnapshot: sports.price,
        billingCycleDaysSnapshot: sports.billingCycleDays,
        startDate: kStart1,
        endDate: kStart1.add(const Duration(days: 30)),
        assignedAt: kStart1,
      ),
      PlanHistoryEntry(
        planId: sports.id,
        planNameSnapshot: sports.name,
        priceSnapshot: sports.price,
        billingCycleDaysSnapshot: sports.billingCycleDays,
        startDate: kStart2,
        endDate: kStart2.add(const Duration(days: 30)),
        assignedAt: kStart2,
      ),
    ],
    customerPayments: [
      Payment(
        id: 'pay_seed_20',
        customerId: 'cust_kavita',
        planId: sports.id,
        planNameSnapshot: sports.name,
        amount: 499,
        method: PaymentMethod.cash,
        timestamp: kStart1,
        note: 'Cash collected',
      ),
      Payment(
        id: 'pay_seed_21',
        customerId: 'cust_kavita',
        planId: sports.id,
        planNameSnapshot: sports.name,
        amount: 350,
        method: PaymentMethod.upi,
        timestamp: kStart2,
        note: 'Partial UPI; ₹149 balance left',
      ),
    ],
  );

  return SeedPayload(
    plans: plans,
    customers: customers,
    payments: payments,
    settings: const AppSettings(
      operationalExpenses: 3200,
      seeded: true,
    ),
  );
}
