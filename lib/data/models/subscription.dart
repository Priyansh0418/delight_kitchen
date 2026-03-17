class Subscription {
  final String id;
  final String userId;
  final String? packageName;
  final String? packageType;
  final String? tiffinPackageId;
  final bool isCustom;
  final Map<String, dynamic>? customPreferences;
  final String quantity;
  final String session;
  final DateTime startDate;
  final DateTime? endDate;
  final String status;
  final DateTime createdAt;

  Subscription({
    required this.id,
    required this.userId,
    this.tiffinPackageId,
    this.packageName,
    this.packageType,
    this.isCustom = false,
    this.customPreferences,
    this.quantity = 'full',
    this.session = 'morning',
    required this.startDate,
    this.endDate,
    this.status = 'active',
    required this.createdAt,
  });

  factory Subscription.fromJson(Map<String, dynamic> json) {
    String? pName;
    String? pType;

    // Parse joined tiffin_packages data
    if (json['tiffin_packages'] != null) {
      final pkg = json['tiffin_packages'];
      pName = pkg['name'];
      pType = pkg['type'];
    }

    return Subscription(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      tiffinPackageId: json['tiffin_package_id'] as String?,
      packageName: pName,
      packageType: pType,
      isCustom: json['is_custom'] as bool? ?? false,
      customPreferences: json['custom_preferences'] as Map<String, dynamic>?,
      quantity: json['quantity'] as String? ?? 'full',
      session: json['session'] as String? ?? 'morning',
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: json['end_date'] != null
          ? DateTime.parse(json['end_date'] as String)
          : null,
      status: json['status'] as String? ?? 'active',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'tiffin_package_id': tiffinPackageId,
      'is_custom': isCustom,
      'custom_preferences': customPreferences,
      'quantity': quantity,
      'session': session,
      'start_date': startDate.toIso8601String().split('T')[0],
      'end_date': endDate?.toIso8601String().split('T')[0],
      'status': status,
    };
  }
}
