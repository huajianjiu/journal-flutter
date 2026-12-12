import 'package:journal/models/trip_item.dart';

class Trip {
  int id;
  String name;
  bool isCurrent;

  List<TripItem>? itemList;

  Trip({
    required this.id,
    required this.name,
    required this.isCurrent,
    this.itemList,
  });

  factory Trip.fromJson(Map<String, dynamic> json) {
    final itemListJson = json['itemList'];
    return Trip(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      name: json['name']?.toString() ?? '',
      isCurrent: json['current'] == true,
      itemList: itemListJson is List
          ? itemListJson
              .whereType<Map>()
              .map((item) => TripItem.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'current': isCurrent,
      'itemList': itemList?.map((item) => item.toJson()).toList() ?? [],
    };
  }

  Trip copyWith({
    int? id,
    String? name,
    bool? isCurrent,
    List<TripItem>? itemList,
  }) {
    return Trip(
      id: id ?? this.id,
      name: name ?? this.name,
      isCurrent: isCurrent ?? this.isCurrent,
      itemList: itemList ??
          this.itemList?.map((item) => item.copyWith()).toList() ??
          [],
    );
  }
}
