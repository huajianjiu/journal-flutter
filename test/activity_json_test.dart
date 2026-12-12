import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/activity.dart';

void main() {
  test('activity list accepts users without avatars', () {
    final activity = Activity.fromJson({
      'activityId': 'ac959c6197b1774f6e',
      'activityName': '测试嘿嘿',
      'userId': 'used8c1fb020454b1f',
      'creatorName': '好享用户4b1f',
      'budget': 1200,
      'remainingBudget': 1200,
      'activated': true,
      'createTime': '2026-12-12 21:21:09',
      'userList': [
        {
          'userId': 'used8c1fb020454b1f',
          'nickname': '好享用户4b1f',
          'avatarUrl': null,
          'vip': false,
          'createTime': '2026-12-12 21:10:02',
        },
      ],
    });

    expect(activity.activityName, '测试嘿嘿');
    expect(activity.userList, hasLength(1));
    expect(activity.userList.single.avatarUrl, isEmpty);
  });

  test('activity list accepts missing optional nested lists', () {
    final activity = Activity.fromJson({
      'activityId': 'activity',
      'activityName': '生活',
      'userId': 'user',
      'creatorName': '用户',
      'activated': 1,
      'createTime': '2026-12-12 21:21:09',
    });

    expect(activity.activated, isTrue);
    expect(activity.userList, isEmpty);
  });
}
