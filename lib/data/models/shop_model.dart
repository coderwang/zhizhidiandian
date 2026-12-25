class ShopModel {
  const ShopModel({
    required this.id,
    required this.name,
    this.area = '',
    this.address = '',
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String area;
  final String address;
  final String note;
  final int createdAt;
  final int updatedAt;

  String get displayLocation {
    final parts = [
      if (area.trim().isNotEmpty) area.trim(),
      if (address.trim().isNotEmpty) address.trim(),
    ];
    return parts.join(' · ');
  }

  ShopModel copyWith({
    String? id,
    String? name,
    String? area,
    String? address,
    String? note,
    int? createdAt,
    int? updatedAt,
  }) {
    return ShopModel(
      id: id ?? this.id,
      name: name ?? this.name,
      area: area ?? this.area,
      address: address ?? this.address,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'area': area,
      'address': address,
      'note': note,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  factory ShopModel.fromMap(Map<String, Object?> map) {
    return ShopModel(
      id: map['id'] as String,
      name: map['name'] as String,
      area: map['area'] as String? ?? '',
      address: map['address'] as String? ?? '',
      note: map['note'] as String? ?? '',
      createdAt: (map['created_at'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updated_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class ShopSummary {
  const ShopSummary({
    required this.shop,
    required this.reviewCount,
    required this.averageRating,
    required this.totalSpent,
  });

  final ShopModel shop;
  final int reviewCount;
  final double averageRating;
  final double totalSpent;
}
