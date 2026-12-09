/// Represents a cable / set-top box subscription plan.
class Plan {
  const Plan({
    required this.id,
    required this.name,
    required this.hdChannelsCount,
    required this.nonHdChannelsCount,
    required this.price,
    this.billingCycleDays = 30,
  });

  final String id;
  final String name;
  final int hdChannelsCount;
  final int nonHdChannelsCount;
  final double price;
  final int billingCycleDays;

  int get totalChannels => hdChannelsCount + nonHdChannelsCount;

  Plan copyWith({
    String? id,
    String? name,
    int? hdChannelsCount,
    int? nonHdChannelsCount,
    double? price,
    int? billingCycleDays,
  }) {
    return Plan(
      id: id ?? this.id,
      name: name ?? this.name,
      hdChannelsCount: hdChannelsCount ?? this.hdChannelsCount,
      nonHdChannelsCount: nonHdChannelsCount ?? this.nonHdChannelsCount,
      price: price ?? this.price,
      billingCycleDays: billingCycleDays ?? this.billingCycleDays,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'hdChannelsCount': hdChannelsCount,
      'nonHdChannelsCount': nonHdChannelsCount,
      'price': price,
      'billingCycleDays': billingCycleDays,
    };
  }

  factory Plan.fromMap(Map<String, dynamic> map, {String? id}) {
    return Plan(
      id: id ?? (map['id'] as String? ?? ''),
      name: map['name'] as String? ?? '',
      hdChannelsCount: (map['hdChannelsCount'] as num?)?.toInt() ?? 0,
      nonHdChannelsCount: (map['nonHdChannelsCount'] as num?)?.toInt() ?? 0,
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
      billingCycleDays: (map['billingCycleDays'] as num?)?.toInt() ?? 30,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Plan &&
        other.id == id &&
        other.name == name &&
        other.hdChannelsCount == hdChannelsCount &&
        other.nonHdChannelsCount == nonHdChannelsCount &&
        other.price == price &&
        other.billingCycleDays == billingCycleDays;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        hdChannelsCount,
        nonHdChannelsCount,
        price,
        billingCycleDays,
      );
}
