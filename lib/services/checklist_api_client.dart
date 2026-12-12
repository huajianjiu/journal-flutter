import 'package:journal/models/item_library_model.dart';
import 'package:journal/models/checklist_template_model.dart';
import 'package:journal/models/trip.dart';
import 'package:journal/models/trip_item.dart';
import 'package:journal/request/request.dart';

typedef ChecklistRequest = Future<dynamic> Function(
  Method method,
  String path, {
  dynamic params,
});

class ChecklistApiException implements Exception {
  final String message;

  const ChecklistApiException(this.message);

  @override
  String toString() => message;
}

class ChecklistApiClient {
  final ChecklistRequest _request;

  ChecklistApiClient({ChecklistRequest? request})
      : _request = request ??
            ((method, path, {params}) =>
                HttpRequest.request(method, path, params: params));

  Future<List<Trip>> listTrips() async {
    final response = await _send(Method.get, '/checklist/trip/list');
    final data = _data(response);
    if (data == null) return <Trip>[];
    if (data is! List) throw const ChecklistApiException('清单列表格式异常');
    return data
        .whereType<Map>()
        .map((item) => Trip.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<Trip?> currentTrip() async {
    final response = await _send(Method.get, '/checklist/trip/detail/current');
    final data = _data(response);
    if (data == null) return null;
    if (data is! Map) throw const ChecklistApiException('当前清单格式异常');
    return Trip.fromJson(Map<String, dynamic>.from(data));
  }

  Future<Trip> tripDetail(int tripId) async {
    final response = await _send(Method.get, '/checklist/trip/detail/$tripId');
    final data = _data(response);
    if (data is! Map) throw const ChecklistApiException('清单详情格式异常');
    return Trip.fromJson(Map<String, dynamic>.from(data));
  }

  Future<Trip> createTrip(String name) async {
    final response = await _send(
      Method.post,
      '/checklist/trip/create',
      params: {'name': name},
    );
    final data = _data(response);
    if (data is! Map) throw const ChecklistApiException('新建清单返回格式异常');
    return Trip.fromJson(Map<String, dynamic>.from(data));
  }

  Future<Trip> updateTrip(Trip trip) async {
    final response = await _send(
      Method.post,
      '/checklist/trip/update',
      params: trip.toJson(),
    );
    return _tripFromResponse(response);
  }

  Future<TripItem> toggleTripItem(int tripItemId, bool isPacked) async {
    final response = await _send(
      Method.post,
      '/checklist/trip/toggle?tripItemId=$tripItemId&isPacked=$isPacked',
    );
    final data = _data(response);
    if (data is! Map) throw const ChecklistApiException('装箱结果格式异常');
    return TripItem.fromJson(Map<String, dynamic>.from(data));
  }

  Future<Trip> switchCurrentTrip(int tripId) async {
    final response = await _send(
      Method.put,
      '/checklist/trip/toggle/$tripId',
    );
    return _tripFromResponse(response);
  }

  Future<void> deleteTrip(int tripId) async {
    final response = await _send(Method.post, '/checklist/trip/delete/$tripId');
    _data(response);
  }

  Future<Trip> instantiateTemplate(int sourceTemplateId, String name) async {
    final response = await _send(
      Method.post,
      '/checklist/trip/instantiate',
      params: {'sourceTemplateId': sourceTemplateId, 'name': name},
    );
    return _tripFromResponse(response);
  }

  Future<List<ItemLibrary>> listItems() async {
    final response = await _send(Method.get, '/checklist/item/list/all');
    final data = _data(response);
    if (data == null) return <ItemLibrary>[];
    if (data is! List) throw const ChecklistApiException('物品列表格式异常');
    return data
        .whereType<Map>()
        .map((item) => ItemLibrary.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<ItemLibrary> addItem({
    required String name,
    required String category,
    String? img,
  }) async {
    final response = await _send(
      Method.post,
      '/checklist/item/add',
      params: {'name': name, 'category': category, 'img': img},
    );
    return _itemFromResponse(response);
  }

  Future<ItemLibrary> updateItem(ItemLibrary item) async {
    final response = await _send(
      Method.post,
      '/checklist/item/update',
      params: {
        'id': item.id,
        'name': item.name,
        'category': item.category,
        'icon': item.icon,
        'img': item.img,
      },
    );
    return _itemFromResponse(response);
  }

  Future<void> deleteItem(int id) async {
    final response = await _send(Method.post, '/checklist/item/delete/$id');
    _data(response);
  }

  Future<List<ChecklistTemplate>> listTemplates() async {
    final response = await _send(Method.get, '/checklist/template/list');
    final data = _data(response);
    if (data == null) return <ChecklistTemplate>[];
    if (data is! List) throw const ChecklistApiException('模板列表格式异常');
    return data
        .whereType<Map>()
        .map((item) =>
            ChecklistTemplate.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<ChecklistTemplate> createTemplate(ChecklistTemplate template) async {
    final response = await _send(
      Method.post,
      '/checklist/template/create',
      params: template.toJson(),
    );
    return _templateFromResponse(response);
  }

  Future<ChecklistTemplate> updateTemplate(ChecklistTemplate template) async {
    final response = await _send(
      Method.post,
      '/checklist/template/update',
      params: template.toJson(),
    );
    return _templateFromResponse(response);
  }

  Future<void> deleteTemplate(int templateId) async {
    final response =
        await _send(Method.post, '/checklist/template/delete/$templateId');
    _data(response);
  }

  Future<ChecklistTemplate> copyTemplate(
      int sourceTemplateId, String newTemplateName) async {
    final response = await _send(
      Method.post,
      '/checklist/template/copy/$sourceTemplateId',
      params: {'newTemplateName': newTemplateName},
    );
    return _templateFromResponse(response);
  }

  ItemLibrary _itemFromResponse(dynamic response) {
    final data = _data(response);
    if (data is! Map) throw const ChecklistApiException('物品数据格式异常');
    final item = ItemLibrary.fromJson(Map<String, dynamic>.from(data));
    if (item.id == null || item.id! <= 0) {
      throw const ChecklistApiException('服务端未返回有效物品 ID');
    }
    return item;
  }

  Trip _tripFromResponse(dynamic response) {
    final data = _data(response);
    if (data is! Map) throw const ChecklistApiException('清单数据格式异常');
    final trip = Trip.fromJson(Map<String, dynamic>.from(data));
    if (trip.id <= 0) {
      throw const ChecklistApiException('服务端未返回有效清单 ID');
    }
    return trip;
  }

  ChecklistTemplate _templateFromResponse(dynamic response) {
    final data = _data(response);
    if (data is! Map) throw const ChecklistApiException('模板数据格式异常');
    final template =
        ChecklistTemplate.fromJson(Map<String, dynamic>.from(data));
    if (template.id == null || template.id! <= 0) {
      throw const ChecklistApiException('服务端未返回有效模板 ID');
    }
    return template;
  }

  dynamic _data(dynamic response) {
    if (response is! Map) {
      throw const ChecklistApiException('服务端返回格式异常');
    }
    if (response['code'] != 0) {
      final message = response['msg'] ?? response['errorMsg'];
      throw ChecklistApiException(
        message is String && message.isNotEmpty ? message : '请求失败，请稍后重试',
      );
    }
    return response['data'];
  }

  Future<dynamic> _send(
    Method method,
    String path, {
    dynamic params,
  }) async {
    dynamic response;
    try {
      response = await _request(method, path, params: params);
    } catch (_) {
      throw const ChecklistApiException('网络连接失败，请检查网络后重试');
    }
    if (response == null) {
      throw const ChecklistApiException('网络连接失败，请检查网络后重试');
    }
    return response;
  }
}
