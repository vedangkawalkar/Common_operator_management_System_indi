/// Supported payment methods for operator collections.
enum PaymentMethod {
  cash('cash', 'Cash'),
  upi('upi', 'UPI');

  const PaymentMethod(this.value, this.label);

  final String value;
  final String label;

  static PaymentMethod fromValue(String? raw) {
    return PaymentMethod.values.firstWhere(
      (m) => m.value == raw,
      orElse: () => PaymentMethod.cash,
    );
  }
}

/// Immutable record of a customer payment.
class Payment {
  const Payment({
    required this.id,
    required this.customerId,
    required this.planId,
    required this.amount,
    required this.method,
    required this.timestamp,
    this.note = '',
    this.planNameSnapshot = '',
  });

  final String id;
  final String customerId;
  final String planId;
  final double amount;
  final PaymentMethod method;
  final DateTime timestamp;
  final String note;
  final String planNameSnapshot;

  Payment copyWith({
    String? id,
    String? customerId,
    String? planId,
    double? amount,
    PaymentMethod? method,
    DateTime? timestamp,
    String? note,
    String? planNameSnapshot,
  }) {
    return Payment(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      planId: planId ?? this.planId,
      amount: amount ?? this.amount,
      method: method ?? this.method,
      timestamp: timestamp ?? this.timestamp,
      note: note ?? this.note,
      planNameSnapshot: planNameSnapshot ?? this.planNameSnapshot,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'customerId': customerId,
      'planId': planId,
      'amount': amount,
      'method': method.value,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'note': note,
      'planNameSnapshot': planNameSnapshot,
    };
  }

  factory Payment.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawTs = map['timestamp'];
    DateTime parsedTs;
    if (rawTs is int) {
      parsedTs = DateTime.fromMillisecondsSinceEpoch(rawTs);
    } else if (rawTs is String) {
      parsedTs = DateTime.tryParse(rawTs) ?? DateTime.now();
    } else if (rawTs != null && rawTs.runtimeType.toString() == 'Timestamp') {
      // Support Firestore Timestamp without importing cloud_firestore in model.
      parsedTs = (rawTs as dynamic).toDate() as DateTime;
    } else {
      parsedTs = DateTime.now();
    }

    return Payment(
      id: id ?? (map['id'] as String? ?? ''),
      customerId: map['customerId'] as String? ?? '',
      planId: map['planId'] as String? ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      method: PaymentMethod.fromValue(map['method'] as String?),
      timestamp: parsedTs,
      note: map['note'] as String? ?? '',
      planNameSnapshot: map['planNameSnapshot'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Payment &&
        other.id == id &&
        other.customerId == customerId &&
        other.planId == planId &&
        other.amount == amount &&
        other.method == method &&
        other.timestamp == timestamp &&
        other.note == note &&
        other.planNameSnapshot == planNameSnapshot;
  }

  @override
  int get hashCode => Object.hash(
        id,
        customerId,
        planId,
        amount,
        method,
        timestamp,
        note,
        planNameSnapshot,
      );
}
