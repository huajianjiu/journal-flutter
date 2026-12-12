// --- 数据模型 ---
class TripItem {
  final int id;
  final int tripId;
  final String itemName;
  bool isPacked;
  final int quantity;

  TripItem({
    required this.id,
    required this.tripId,
    required this.itemName,
    required this.isPacked,
    required this.quantity,
  });

  factory TripItem.fromJson(Map<String, dynamic> json) {
    return TripItem(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      tripId: json['tripId'] is num ? (json['tripId'] as num).toInt() : 0,
      itemName: json['itemName']?.toString() ?? '',
      isPacked: json['isPacked'] == true,
      quantity: json['quantity'] is num ? (json['quantity'] as num).toInt() : 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tripId': tripId,
      'itemName': itemName,
      'isPacked': isPacked,
      'quantity': quantity,
    };
  }

  TripItem copyWith({
    int? id,
    int? tripId,
    String? itemName,
    bool? isPacked,
    int? quantity,
  }) {
    return TripItem(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      itemName: itemName ?? this.itemName,
      isPacked: isPacked ?? this.isPacked,
      quantity: quantity ?? this.quantity,
    );
  }
}
