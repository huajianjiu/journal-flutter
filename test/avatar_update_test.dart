import 'package:flutter_test/flutter_test.dart';
import 'package:journal/models/user.dart';
import 'package:journal/pages/profile/avatar_update.dart';

void main() {
  test('avatar update replaces the user object and preserves profile fields',
      () {
    final current = User(
      userId: 'user',
      nickname: '小张',
      createTime: '2026-12-13',
      vip: true,
      telephone: '15239942355',
      avatarUrl: 'https://cdn.example/old.png',
    );

    final updated = userWithAvatarUrl(
      current,
      'https://cdn.example/new.png',
    );

    expect(identical(updated, current), isFalse);
    expect(updated.userId, 'user');
    expect(updated.nickname, '小张');
    expect(updated.vip, isTrue);
    expect(updated.telephone, '15239942355');
    expect(updated.avatarUrl, 'https://cdn.example/new.png');
  });
}
