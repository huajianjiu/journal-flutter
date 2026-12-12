import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:journal/models/checklist_template_model.dart';
import 'package:journal/models/item_library_model.dart';
import 'package:journal/models/trip.dart';
import 'package:journal/models/trip_item.dart';
import 'package:journal/pages/mission_dashboard/pages/item_template/controller.dart';
import 'package:journal/services/checklist_api_client.dart';

void main() {
  test('trip update returns server item IDs and preserves ordering', () async {
    final client = ChecklistApiClient(
      request: (method, path, {params}) async {
        if (path == '/checklist/trip/update') {
          return {
            'code': 0,
            'data': {
              'id': 12,
              'name': '出差',
              'current': true,
              'itemList': [
                {
                  'id': 31,
                  'tripId': 12,
                  'itemName': '身份证',
                  'isPacked': false,
                  'quantity': 1,
                },
                {
                  'id': 32,
                  'tripId': 12,
                  'itemName': '充电器',
                  'isPacked': false,
                  'quantity': 2,
                },
              ],
            },
          };
        }
        throw StateError('unexpected path $path');
      },
    );

    final updated = await client.updateTrip(Trip(
      id: 12,
      name: '出差',
      isCurrent: true,
      itemList: [
        TripItem(
          id: 31,
          tripId: 12,
          itemName: '身份证',
          isPacked: false,
          quantity: 1,
        ),
        TripItem(
          id: 0,
          tripId: 12,
          itemName: '充电器',
          isPacked: false,
          quantity: 2,
        ),
      ],
    ));

    expect(updated.itemList!.map((item) => item.id), [31, 32]);
    expect(updated.itemList!.last.quantity, 2);
  });

  test('toggle and current switch use real server objects', () async {
    final client = ChecklistApiClient(
      request: (method, path, {params}) async {
        if (path.contains('/trip/toggle?tripItemId=31')) {
          return {
            'code': 0,
            'data': {
              'id': 31,
              'tripId': 12,
              'itemName': '身份证',
              'isPacked': true,
              'quantity': 1,
            },
          };
        }
        if (path == '/checklist/trip/toggle/12') {
          return {
            'code': 0,
            'data': {
              'id': 12,
              'name': '出差',
              'current': true,
              'itemList': [],
            },
          };
        }
        throw StateError('unexpected path $path');
      },
    );

    final item = await client.toggleTripItem(31, true);
    final trip = await client.switchCurrentTrip(12);

    expect(item.isPacked, isTrue);
    expect(trip.isCurrent, isTrue);
  });

  test('instantiate request sends only template id and name', () async {
    dynamic captured;
    final client = ChecklistApiClient(
      request: (method, path, {params}) async {
        captured = params;
        return {
          'code': 0,
          'data': {
            'id': 20,
            'name': '上海出差',
            'current': true,
            'itemList': [
              {
                'id': 71,
                'tripId': 20,
                'itemName': '身份证',
                'isPacked': false,
                'quantity': 2,
              },
            ],
          },
        };
      },
    );

    final trip = await client.instantiateTemplate(5, '上海出差');

    expect(captured, {
      'sourceTemplateId': 5,
      'name': '上海出差',
    });
    expect(trip.itemList!.single.id, 71);
  });

  test('template sync keeps template item ID separate from library item ID',
      () async {
    final request = _templateUpdateRequest(
      itemIds: [51, 52],
      sourceIds: [31, 32],
    );
    final controller = TemplateListController(
      checklistApiClient: ChecklistApiClient(request: request),
    );
    final template = ChecklistTemplate(
      id: 5,
      userId: 'user',
      name: '周末旅行',
      category: '旅行',
      itemList: [
        TemplateItem(
          id: 51,
          templateId: 5,
          itemId: 31,
          itemName: '身份证',
          category: '证件',
          quantity: 2,
        ),
      ],
    );
    controller.allTemplates.assignAll([template.deepCopy()]);

    final saved = await controller.syncItemsToTemplate(
      template,
      [
        ItemLibrary(id: 31, name: '身份证', category: '证件'),
        ItemLibrary(id: 32, name: '充电器', category: '数码产品'),
      ],
      null,
    );

    expect(saved, isTrue);
    final updated = controller.allTemplates.single;
    expect(updated.itemList!.map((item) => item.id), [51, 52]);
    expect(updated.itemList!.map((item) => item.itemId), [31, 32]);
  });

  test('template update failure keeps the previous local snapshot', () async {
    final controller = TemplateListController(
      checklistApiClient: ChecklistApiClient(
        request: (method, path, {params}) async => {
          'code': 405,
          'msg': '无资源访问权限，或不存在',
          'data': null,
        },
      ),
    );
    final original = ChecklistTemplate(
      id: 5,
      userId: 'user',
      name: '原模板',
      category: '旅行',
      itemList: [
        TemplateItem(
          id: 51,
          templateId: 5,
          itemId: 31,
          itemName: '身份证',
          quantity: 1,
        ),
      ],
    );
    controller.allTemplates.assignAll([original.deepCopy()]);

    final saved = await controller.updateTemplate(
      original.deepCopy(name: '新模板'),
      null,
    );

    expect(saved, isFalse);
    expect(controller.allTemplates.single.name, '原模板');
  });

  test('template item deep copy keeps persistent ID and source ID', () {
    final item = TemplateItem(
      id: 51,
      templateId: 5,
      itemId: 31,
      itemName: '身份证',
      quantity: 2,
    );

    final copy = item.deepCopy(templateId: 6);

    expect(copy.id, 51);
    expect(copy.templateId, 6);
    expect(copy.itemId, 31);
    expect(copy.quantity, 2);
  });
}

ChecklistRequest _templateUpdateRequest({
  required List<int> itemIds,
  required List<int> sourceIds,
}) {
  return (method, path, {params}) async {
    if (path != '/checklist/template/update') {
      throw StateError('unexpected path $path');
    }
    return {
      'code': 0,
      'data': {
        'id': 5,
        'userId': 'user',
        'name': '周末旅行',
        'category': '旅行',
        'createTime': '2026-12-12 18:00:00',
        'itemCount': itemIds.length,
        'itemList': [
          for (var index = 0; index < itemIds.length; index++)
            {
              'id': itemIds[index],
              'templateId': 5,
              'itemId': sourceIds[index],
              'itemName': index == 0 ? '身份证' : '充电器',
              'category': index == 0 ? '证件' : '数码产品',
              'quantity': index == 0 ? 2 : 1,
            },
        ],
      },
    };
  };
}
