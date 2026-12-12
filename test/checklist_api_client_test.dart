import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/item_library_model.dart';
import 'package:journal/services/checklist_api_client.dart';

void main() {
  test('current trip data:null is a successful empty state', () async {
    final client = ChecklistApiClient(
      request: (method, path, {params}) async => {
        'code': 0,
        'msg': 'success',
        'data': null,
      },
    );

    expect(await client.currentTrip(), isNull);
  });

  test('list checks code and returns an empty list for data:null', () async {
    final client = ChecklistApiClient(
      request: (method, path, {params}) async => {
        'code': 0,
        'data': null,
      },
    );

    expect(await client.listTrips(), isEmpty);
    expect(await client.listItems(), isEmpty);
  });

  test('add item returns the server object with real id', () async {
    final client = ChecklistApiClient(
      request: (method, path, {params}) async => {
        'code': 0,
        'data': {
          'id': 31,
          'userId': 'user',
          'name': '身份证',
          'category': '证件',
          'icon': null,
          'img': null,
          'createTime': '2026-12-12 18:00:00',
        },
      },
    );

    final item = await client.addItem(name: '身份证', category: '证件');

    expect(item.id, 31);
    expect(item.userId, 'user');
    expect(item.createTime, '2026-12-12 18:00:00');
  });

  test('create trip returns current flag and itemList contract', () async {
    final client = ChecklistApiClient(
      request: (method, path, {params}) async => {
        'code': 0,
        'data': {
          'id': 12,
          'name': '出差',
          'current': true,
          'itemList': [],
        },
      },
    );

    final trip = await client.createTrip('出差');

    expect(trip.id, 12);
    expect(trip.isCurrent, isTrue);
    expect(trip.itemList, isEmpty);
  });

  test('business errors surface the server message', () async {
    final client = ChecklistApiClient(
      request: (method, path, {params}) async => {
        'code': 405,
        'msg': '无资源访问权限，或不存在',
        'data': null,
      },
    );

    await expectLater(
      client.updateItem(ItemLibrary(id: 8, name: '护照', category: '证件')),
      throwsA(
        isA<ChecklistApiException>()
            .having((e) => e.message, 'message', contains('无资源访问权限')),
      ),
    );
  });

  test('network null does not create a secondary exception', () async {
    final client = ChecklistApiClient(
      request: (method, path, {params}) async => null,
    );

    await expectLater(
      client.listItems(),
      throwsA(
        isA<ChecklistApiException>()
            .having((e) => e.message, 'message', contains('网络连接失败')),
      ),
    );
  });
}
