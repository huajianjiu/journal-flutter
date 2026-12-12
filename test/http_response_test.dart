import 'package:flutter_test/flutter_test.dart';
import 'package:journal/pages/chat/chat_request_guard.dart';
import 'package:journal/request/http_response.dart';

void main() {
  test('Result reads the backend msg field used by business errors', () {
    final result = Result<dynamic>.fromJson({
      'code': 405,
      'msg': '信息提取失败',
      'data': null,
    });

    expect(result.code, 405);
    expect(result.errorMsg, '信息提取失败');
    expect(
      shouldFallbackToChat(result.code!, result.errorMsg!),
      isTrue,
    );
  });

  test('Result still supports the legacy errorMsg field', () {
    final result = Result<dynamic>.fromJson({
      'code': 500,
      'errorMsg': '系统错误',
      'data': null,
    });

    expect(result.errorMsg, '系统错误');
  });
}
