
class FoodBatch {
  final int? id;
  final int foodItemId;
  final double quantity;
  final String unit;
  final String purchaseDate;
  final String? expiryDate;
  final double? pricePerUnit;
  final String? notes;
  final String createdAt;
  final String updatedAt;
  final int isArchived;

  const FoodBatch({
    this.id,
    required this.foodItemId,
    required this.quantity,
    required this.unit,
    required this.purchaseDate,
    this.expiryDate,
    this.pricePerUnit,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.isArchived = 0,
  });

  factory FoodBatch.fromMap(Map<String, dynamic> map) {
    return FoodBatch(
      id: map['id'] as int?,
      foodItemId: map['food_item_id'] as int,
      quantity: (map['quantity'] as num).toDouble(),
      unit: map['unit'] as String,
      purchaseDate: map['purchase_date'] as String,
      expiryDate: map['expiry_date'] as String?,
      pricePerUnit: map['price_per_unit'] == null
          ? null
          : (map['price_per_unit'] as num).toDouble(),
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
      isArchived: map['is_archived'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'food_item_id': foodItemId,
      'quantity': quantity,
      'unit': unit,
      'purchase_date': purchaseDate,
      'expiry_date': expiryDate,
      'price_per_unit': pricePerUnit,
      'notes': notes,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'is_archived': isArchived,
    };
  }
}
