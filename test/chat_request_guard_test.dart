import 'package:flutter_test/flutter_test.dart';
import 'package:journal/pages/chat/chat_request_guard.dart';

void main() {
  test('duplicate text is ignored inside the protection window', () {
    final guard = ChatRequestGuard(
      duplicateWindow: const Duration(milliseconds: 800),
    );
    final firstAt = DateTime(2026, 12, 13, 10);

    final first = guard.begin('今天有点累', now: firstAt);
    final duplicate = guard.begin(
      ' 今天有点累 ',
      now: firstAt.add(const Duration(milliseconds: 500)),
    );

    expect(first, isPositive);
    expect(duplicate, -1);
    expect(guard.isCurrent(first), isTrue);
  });

  test('new request invalidates stale responses', () {
    final guard = ChatRequestGuard();
    final first = guard.begin('第一句');
    final second = guard.begin('第二句');

    expect(guard.isCurrent(first), isFalse);
    expect(guard.isCurrent(second), isTrue);
  });

  test('only AI format failure enters chat fallback', () {
    expect(shouldFallbackToChat(405, '信息提取失败'), isTrue);
    expect(shouldFallbackToChat(405, '无资源访问权限，或不存在'), isFalse);
    expect(shouldFallbackToChat(10005, 'Network error'), isFalse);
    expect(shouldFallbackToChat(500, '系统错误'), isFalse);
    expect(shouldFallbackToChat(809, '操作过于频繁'), isFalse);
  });
}
