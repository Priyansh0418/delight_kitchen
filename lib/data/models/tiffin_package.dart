enum ItemType { veg, nonVeg }

class TiffinPackage {
  final String id;
  final String name;
  final String? description;
  final double priceFull;
  final double priceHalf;
  final String type; // 'veg' or 'non_veg'
  final bool isActive;

  TiffinPackage({
    required this.id,
    required this.name,
    this.description,
    required this.priceFull,
    required this.priceHalf,
    required this.type,
    required this.isActive,
  });

  factory TiffinPackage.fromJson(Map<String, dynamic> json) {
    return TiffinPackage(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      priceFull: (json['price_full'] as num).toDouble(),
      priceHalf: (json['price_half'] as num).toDouble(),
      type: json['type'] as String,
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}
