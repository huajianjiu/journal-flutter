class ChecklistTemplate {
  int? id;
  String? userId;
  String? name;
  String? description;
  String? category;
  String? createTime;
  int? itemCount;
  List<TemplateItem>? itemList;

  ChecklistTemplate({
    this.id,
    this.userId,
    this.name,
    this.description,
    this.category,
    this.createTime,
    this.itemCount,
    this.itemList,
  });

  factory ChecklistTemplate.fromJson(Map<String, dynamic> json) {
    final rawItems = json['itemList'];
    return ChecklistTemplate(
      id: json['id'] is num ? (json['id'] as num).toInt() : null,
      userId: json['userId']?.toString(),
      name: json['name']?.toString(),
      description: json['description']?.toString(),
      category: json['category']?.toString(),
      createTime: json['createTime']?.toString(),
      itemCount:
          json['itemCount'] is num ? (json['itemCount'] as num).toInt() : 0,
      itemList: rawItems is List
          ? rawItems
              .whereType<Map>()
              .map((i) => TemplateItem.fromJson(Map<String, dynamic>.from(i)))
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'name': name,
      'description': description,
      'category': category,
      'createTime': createTime,
      'itemCount': itemCount,
      'itemList': itemList?.map((i) => i.toJson()).toList(),
    };
  }

  ChecklistTemplate deepCopy({int? id, String? name}) {
    final copiedItems = itemList
            ?.map((item) => item.deepCopy(templateId: id ?? this.id))
            .toList() ??
        [];
    return ChecklistTemplate(
      id: id ?? this.id,
      userId: userId,
      name: name ?? this.name,
      description: description,
      category: category,
      createTime: createTime,
      itemCount: copiedItems.length,
      itemList: copiedItems,
    );
  }
}

class TemplateItem {
  int? id;
  int? templateId;
  int? itemId;
  int? quantity;
  String? category;
  String? itemName;
  String? userId;
  String? img;

  TemplateItem({
    this.id,
    this.templateId,
    this.itemId,
    this.quantity,
    this.category,
    this.itemName,
    this.userId,
    this.img,
  });

  factory TemplateItem.fromJson(Map<String, dynamic> json) {
    return TemplateItem(
      id: json['id'] is num ? (json['id'] as num).toInt() : 0,
      templateId: json['templateId'] is num
          ? (json['templateId'] as num).toInt()
          : null,
      itemId: json['itemId'] is num ? (json['itemId'] as num).toInt() : null,
      quantity: json['quantity'] is num ? (json['quantity'] as num).toInt() : 1,
      category: json['category']?.toString(),
      itemName: json['itemName']?.toString(),
      userId: json['userId']?.toString(),
      img: json['img']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'templateId': templateId,
      'itemId': itemId,
      'quantity': quantity,
      'category': category,
      'itemName': itemName,
      'userId': userId,
      'img': img,
    };
  }

  TemplateItem deepCopy({int? templateId}) {
    return TemplateItem(
      id: id,
      templateId: templateId ?? this.templateId,
      itemId: itemId,
      quantity: quantity,
      category: category,
      itemName: itemName,
      userId: userId,
      img: img,
    );
  }

  @override
  String toString() {
    return "TemplateItem(id: $id, templateId: $templateId, itemId: $itemId, quantity: $quantity, category: $category, itemName: $itemName, userId: $userId, img: $img)";
  }
}
