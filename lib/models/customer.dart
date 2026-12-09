import 'package:flutter/foundation.dart';

/// Snapshot of a plan subscription period in a customer's history.
/// Preserves the plan name and price at the time of subscription so later
/// plan edits never corrupt historical records.
class PlanHistoryEntry {
  const PlanHistoryEntry({
    required this.planId,
    required this.planNameSnapshot,
    required this.priceSnapshot,
    required this.billingCycleDaysSnapshot,
    required this.startDate,
    required this.endDate,
    required this.assignedAt,
  });

  final String planId;
  final String planNameSnapshot;
  final double priceSnapshot;
  final int billingCycleDaysSnapshot;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime assignedAt;

  Map<String, dynamic> toMap() {
    return {
      'planId': planId,
      'planNameSnapshot': planNameSnapshot,
      'priceSnapshot': priceSnapshot,
      'billingCycleDaysSnapshot': billingCycleDaysSnapshot,
      'startDate': startDate.millisecondsSinceEpoch,
      'endDate': endDate.millisecondsSinceEpoch,
      'assignedAt': assignedAt.millisecondsSinceEpoch,
    };
  }

  factory PlanHistoryEntry.fromMap(Map<String, dynamic> map) {
    return PlanHistoryEntry(
      planId: map['planId'] as String? ?? '',
      planNameSnapshot: map['planNameSnapshot'] as String? ?? '',
      priceSnapshot: (map['priceSnapshot'] as num?)?.toDouble() ?? 0.0,
      billingCycleDaysSnapshot:
          (map['billingCycleDaysSnapshot'] as num?)?.toInt() ?? 30,
      startDate: _parseDate(map['startDate']),
      endDate: _parseDate(map['endDate']),
      assignedAt: _parseDate(map['assignedAt']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PlanHistoryEntry &&
        other.planId == planId &&
        other.planNameSnapshot == planNameSnapshot &&
        other.priceSnapshot == priceSnapshot &&
        other.billingCycleDaysSnapshot == billingCycleDaysSnapshot &&
        other.startDate == startDate &&
        other.endDate == endDate &&
        other.assignedAt == assignedAt;
  }

  @override
  int get hashCode => Object.hash(
        planId,
        planNameSnapshot,
        priceSnapshot,
        billingCycleDaysSnapshot,
        startDate,
        endDate,
        assignedAt,
      );
}

enum CustomerStatus {
  active,
  overdue,
  overpaid,
  expired,
}

/// Represents a cable / set-top box subscriber.
/// [balanceDue] > 0 means overdue; < 0 means overpaid / advance credit.
/// [paymentHistory] stores normalized payment IDs referencing [Payment.id].
class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.phoneOrStbId,
    required this.activePlanId,
    required this.planStartDate,
    required this.planEndDate,
    required this.balanceDue,
    required this.planHistory,
    required this.paymentHistory,
  });

  final String id;
  final String name;
  final String phoneOrStbId;
  final String activePlanId;
  final DateTime planStartDate;
  final DateTime planEndDate;
  final double balanceDue;
  final List<PlanHistoryEntry> planHistory;
  final List<String> paymentHistory;

  bool get isOverdue => balanceDue > 0.009;
  bool get isOverpaid => balanceDue < -0.009;
  bool isExpiredAt(DateTime now) => planEndDate.isBefore(now);

  CustomerStatus primaryStatusAt(DateTime now) {
    if (isOverdue) return CustomerStatus.overdue;
    if (isExpiredAt(now)) return CustomerStatus.expired;
    if (isOverpaid) return CustomerStatus.overpaid;
    return CustomerStatus.active;
  }

  Customer copyWith({
    String? id,
    String? name,
    String? phoneOrStbId,
    String? activePlanId,
    DateTime? planStartDate,
    DateTime? planEndDate,
    double? balanceDue,
    List<PlanHistoryEntry>? planHistory,
    List<String>? paymentHistory,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneOrStbId: phoneOrStbId ?? this.phoneOrStbId,
      activePlanId: activePlanId ?? this.activePlanId,
      planStartDate: planStartDate ?? this.planStartDate,
      planEndDate: planEndDate ?? this.planEndDate,
      balanceDue: balanceDue ?? this.balanceDue,
      planHistory: planHistory ?? this.planHistory,
      paymentHistory: paymentHistory ?? this.paymentHistory,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phoneOrStbId': phoneOrStbId,
      'activePlanId': activePlanId,
      'planStartDate': planStartDate.millisecondsSinceEpoch,
      'planEndDate': planEndDate.millisecondsSinceEpoch,
      'balanceDue': balanceDue,
      'planHistory': planHistory.map((e) => e.toMap()).toList(),
      'paymentHistory': paymentHistory,
    };
  }

  factory Customer.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawPlanHistory = map['planHistory'] as List<dynamic>? ?? const [];
    final rawPaymentHistory =
        map['paymentHistory'] as List<dynamic>? ?? const [];

    return Customer(
      id: id ?? (map['id'] as String? ?? ''),
      name: map['name'] as String? ?? '',
      phoneOrStbId: map['phoneOrStbId'] as String? ?? '',
      activePlanId: map['activePlanId'] as String? ?? '',
      planStartDate: _parseDate(map['planStartDate']),
      planEndDate: _parseDate(map['planEndDate']),
      balanceDue: (map['balanceDue'] as num?)?.toDouble() ?? 0.0,
      planHistory: rawPlanHistory
          .whereType<Map>()
          .map((e) => PlanHistoryEntry.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      paymentHistory: rawPaymentHistory.map((e) => e.toString()).toList(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Customer &&
        other.id == id &&
        other.name == name &&
        other.phoneOrStbId == phoneOrStbId &&
        other.activePlanId == activePlanId &&
        other.planStartDate == planStartDate &&
        other.planEndDate == planEndDate &&
        other.balanceDue == balanceDue &&
        listEquals(other.planHistory, planHistory) &&
        listEquals(other.paymentHistory, paymentHistory);
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        phoneOrStbId,
        activePlanId,
        planStartDate,
        planEndDate,
        balanceDue,
        Object.hashAll(planHistory),
        Object.hashAll(paymentHistory),
      );
}

DateTime _parseDate(dynamic raw) {
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
  if (raw != null && raw.runtimeType.toString() == 'Timestamp') {
    return (raw as dynamic).toDate() as DateTime;
  }
  return DateTime.now();
}
