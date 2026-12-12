import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:journal/models/item_library_model.dart';
import 'package:journal/pages/mission_dashboard/pages/item_library/controller.dart';
import 'package:journal/pages/mission_dashboard/pages/trip_checklist/controller.dart';
import 'package:journal/services/checklist_api_client.dart';

void main() {
  test('item add uses backend id and blocks duplicate submits', () async {
    final finish = Completer<dynamic>();
    var requests = 0;
    final controller = ItemLibraryController(
      checklistApiClient: ChecklistApiClient(
        request: (method, path, {params}) {
          requests++;
          return finish.future;
        },
      ),
    );

    final first = controller.addItem('身份证', '', null, null);
    await Future<void>.delayed(Duration.zero);
    final duplicate = await controller.addItem('身份证', '', null, null);

    expect(duplicate, isFalse);
    expect(requests, 1);

    finish.complete({
      'code': 0,
      'data': {
        'id': 31,
        'userId': 'user',
        'name': '身份证',
        'category': '其它',
        'icon': null,
        'img': null,
        'createTime': '2026-12-12 18:00:00',
      },
    });

    expect(await first, isTrue);
    expect(controller.allItems.single.id, 31);
    expect(controller.isSubmitting.value, isFalse);
  });

  test('failed update keeps the original local item', () async {
    final controller = ItemLibraryController(
      checklistApiClient: ChecklistApiClient(
        request: (method, path, {params}) async => {
          'code': 405,
          'msg': '无资源访问权限，或不存在',
          'data': null,
        },
      ),
    );
    final original = ItemLibrary(
      id: 8,
      userId: 'user',
      name: '身份证',
      category: '证件',
    );
    controller.allItems.assignAll([original]);

    final updated = await controller.updateItem(
      ItemLibrary(id: 8, name: '护照', category: '证件'),
      null,
    );

    expect(updated, isFalse);
    expect(controller.allItems.single.name, '身份证');
  });

  test('failed delete keeps the item', () async {
    final controller = ItemLibraryController(
      checklistApiClient: ChecklistApiClient(
        request: (method, path, {params}) async => {
          'code': 405,
          'msg': '无资源访问权限，或不存在',
          'data': null,
        },
      ),
    );
    controller.allItems.assignAll([
      ItemLibrary(id: 8, userId: 'user', name: '身份证', category: '证件'),
    ]);

    final deleted = await controller.deleteItem(8, null);

    expect(deleted, isFalse);
    expect(controller.allItems.single.id, 8);
  });

  test('trip list controller checks Result and updates the list', () async {
    final controller = TripListController(
      checklistApiClient: ChecklistApiClient(
        request: (method, path, {params}) async => {
          'code': 0,
          'data': [
            {'id': 1, 'name': '出差', 'current': true, 'itemList': []},
            {'id': 2, 'name': '周末', 'current': false, 'itemList': []},
          ],
        },
      ),
    );

    await controller.fetchTrips();

    expect(controller.allTrips.map((trip) => trip.id), [1, 2]);
    expect(controller.allTrips.first.itemList, isEmpty);
    expect(controller.isLoading.value, isFalse);
  });

  test('trip list controller swallows business failures safely', () async {
    final controller = TripListController(
      checklistApiClient: ChecklistApiClient(
        request: (method, path, {params}) async => {
          'code': 401,
          'msg': '参数错误',
          'data': null,
        },
      ),
    );

    await controller.fetchTrips();

    expect(controller.allTrips, isEmpty);
    expect(controller.isLoading.value, isFalse);
  });
}
