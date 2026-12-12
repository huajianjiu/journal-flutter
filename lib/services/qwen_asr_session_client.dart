import 'package:journal/request/request.dart';

typedef QwenAsrSessionFetcher = Future<dynamic> Function();

class QwenAsrSession {
  const QwenAsrSession({
    required this.token,
    required this.expiresAt,
    required this.wsUrl,
    required this.model,
  });

  final String token;
  final int expiresAt;
  final String wsUrl;
  final String model;
}

class QwenAsrException implements Exception {
  const QwenAsrException(this.message);

  final String message;

  @override
  String toString() => message;
}

class QwenAsrSessionClient {
  QwenAsrSessionClient({QwenAsrSessionFetcher? fetcher})
      : _fetcher = fetcher ??
            (() => HttpRequest.request<dynamic>(
                  Method.get,
                  '/ai/asr/session',
                ));

  final QwenAsrSessionFetcher _fetcher;

  Future<QwenAsrSession> createSession() async {
    final response = await _fetcher();
    if (response is! Map) {
      throw const QwenAsrException('语音会话服务响应异常');
    }
    if (response['code'] != 0) {
      final message = response['msg'] ?? response['errorMsg'];
      throw QwenAsrException(
        message is String && message.isNotEmpty ? message : '语音识别暂不可用，请稍后重试',
      );
    }
    final data = response['data'];
    if (data is! Map) {
      throw const QwenAsrException('语音会话数据格式错误');
    }
    final token = data['token'];
    final wsUrl = data['wsUrl'];
    final expiresAt = data['expiresAt'];
    final model = data['model'];
    if (token is! String ||
        token.isEmpty ||
        wsUrl is! String ||
        wsUrl.isEmpty ||
        expiresAt is! num ||
        model is! String ||
        model.isEmpty) {
      throw const QwenAsrException('语音会话数据不完整');
    }
    return QwenAsrSession(
      token: token,
      expiresAt: expiresAt.toInt(),
      wsUrl: wsUrl,
      model: model,
    );
  }
}
