import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/activity.dart';
import 'package:journal/pages/create_activity/controller.dart';

void main() {
  test('incomplete create response still fills the generated activity id', () {
    final local = Activity.empty()
      ..activityName = '生活'
      ..budget = 100
      ..activated = true;

    final result = mergeCreatedActivityResponse(local, {
      'activityId': 'created-id',
      'userId': 'jwt-user',
      'remainingBudget': 100,
      'activated': true,
      'userList': [
        {
          'userId': 'jwt-user',
          'nickname': '用户',
          'avatarUrl': null,
          'vip': false,
          'createTime': '2026-12-12 21:30:00',
        },
      ],
    });

    expect(result.activityId, 'created-id');
    expect(result.userId, 'jwt-user');
    expect(result.activityName, '生活');
    expect(result.remainingBudget, 100);
    expect(result.activated, isTrue);
    expect(result.userList, isEmpty);
  });

  test('create response without id leaves the local activity unchanged', () {
    final local = Activity.empty()..activityName = '生活';

    final result = mergeCreatedActivityResponse(local, {'userId': 'jwt-user'});

    expect(result.activityId, isEmpty);
    expect(result.activityName, '生活');
    expect(result.userId, isEmpty);
  });
}
