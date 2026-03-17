class Order {
  final String id;
  final String userId;
  final String subscriptionId;
  final String
  status; // 'pending', 'preparing', 'out_for_delivery', 'delivered'
  final DateTime deliveryDate;
  final String? session; // 'morning', 'evening'
  final String? type; // 'veg', 'non_veg'
  final DateTime createdAt;

  // Joined Data
  final String? userName;
  final String? userAddress;
  final String? userPhone;

  Order({
    required this.id,
    required this.userId,
    required this.subscriptionId,
    required this.status,
    required this.deliveryDate,
    this.session,
    this.type,
    required this.createdAt,
    this.userName,
    this.userAddress,
    this.userPhone,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    // Handle joined profile data
    String? name;
    String? address;
    String? phone;

    if (json['profiles'] != null) {
      final profile = json['profiles'];
      name = profile['full_name'];
      address = profile['address'];
      phone = profile['phone'];
    }

    return Order(
      id: json['id'],
      userId: json['user_id'],
      subscriptionId: json['subscription_id'],
      status: json['status'] ?? 'pending',
      deliveryDate: DateTime.parse(json['date']), // DB col is 'date'
      session: json['session'], // 'morning' or 'evening'
      type: json['item_type'], // DB col is 'item_type'
      createdAt: DateTime.parse(json['created_at']),
      userName: name,
      userAddress: address,
      userPhone: phone,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'subscription_id': subscriptionId,
      'status': status,
      'date': deliveryDate.toIso8601String(),
      'item_type': type,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
