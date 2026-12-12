import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:journal/services/qwen_asr_session_client.dart';
import 'package:journal/services/qwen_asr_socket.dart';
import 'package:journal/services/qwen_asr_socket_factory.dart';

typedef QwenAsrSocketConnector = QwenAsrSocket Function(
  Uri uri, {
  required Map<String, String> headers,
});

enum QwenAsrEventType { preview, completed, failed, finished, ignored }

class QwenAsrEvent {
  const QwenAsrEvent(this.type, {this.text = '', this.errorMessage = ''});

  final QwenAsrEventType type;
  final String text;
  final String errorMessage;

  static QwenAsrEvent parse(dynamic raw) {
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! Map) return const QwenAsrEvent(QwenAsrEventType.ignored);
      switch (decoded['type']) {
        case 'conversation.item.input_audio_transcription.text':
          return QwenAsrEvent(
            QwenAsrEventType.preview,
            text: '${decoded['text'] ?? ''}${decoded['stash'] ?? ''}',
          );
        case 'conversation.item.input_audio_transcription.completed':
          return QwenAsrEvent(
            QwenAsrEventType.completed,
            text: (decoded['transcript'] ?? '').toString().trim(),
          );
        case 'conversation.item.input_audio_transcription.failed':
        case 'error':
          final error = decoded['error'];
          return QwenAsrEvent(
            QwenAsrEventType.failed,
            errorMessage: error is Map
                ? (error['message'] ?? '语音识别失败，请重试').toString()
                : '语音识别失败，请重试',
          );
        case 'session.finished':
          return const QwenAsrEvent(QwenAsrEventType.finished);
        default:
          return const QwenAsrEvent(QwenAsrEventType.ignored);
      }
    } catch (_) {
      return const QwenAsrEvent(
        QwenAsrEventType.failed,
        errorMessage: '语音识别数据格式异常',
      );
    }
  }
}

class QwenRealtimeAsrClient {
  QwenRealtimeAsrClient({
    QwenAsrSessionClient? sessionClient,
    QwenAsrSocketConnector? connector,
  })  : _sessionClient = sessionClient ?? QwenAsrSessionClient(),
        _connector = connector ?? createQwenAsrSocket;

  final QwenAsrSessionClient _sessionClient;
  final QwenAsrSocketConnector _connector;

  QwenAsrSocket? _socket;
  StreamSubscription<dynamic>? _subscription;
  Completer<String>? _finalResult;
  String _finalTranscript = '';
  bool _closed = false;

  Future<void> connect({
    required void Function(String preview) onPreview,
    required void Function(QwenAsrException error) onError,
  }) async {
    await _closePreviousSession();
    final session = await _sessionClient.createSession();
    _finalResult = Completer<String>();
    _finalTranscript = '';
    _closed = false;
    _socket = _connector(
      Uri.parse(session.wsUrl),
      headers: {
        'Authorization': 'Bearer ${session.token}',
        'OpenAI-Beta': 'realtime=v1',
      },
    );
    _subscription = _socket!.stream.listen(
      (event) => _handleEvent(event, onPreview: onPreview, onError: onError),
      onError: (Object error) {
        const failure = QwenAsrException('语音连接中断，请重试');
        onError(failure);
        _completeError(failure);
      },
      onDone: () {
        if (!_closed && !(_finalResult?.isCompleted ?? true)) {
          const failure = QwenAsrException('语音连接已断开，请重试');
          onError(failure);
          _completeError(failure);
        }
      },
      cancelOnError: false,
    );
    await _socket!.ready;
    _socket!.send(jsonEncode({
      'event_id': 'session_update_${DateTime.now().millisecondsSinceEpoch}',
      'type': 'session.update',
      'session': {
        'input_audio_format': 'pcm',
        'sample_rate': 16000,
        'input_audio_transcription': {'language': 'zh'},
        'turn_detection': null,
      },
    }));
  }

  void appendPcm(Uint8List pcm) {
    final socket = _socket;
    if (_closed || socket == null || pcm.isEmpty) return;
    socket.send(jsonEncode({
      'event_id': 'audio_${DateTime.now().microsecondsSinceEpoch}',
      'type': 'input_audio_buffer.append',
      'audio': base64Encode(pcm),
    }));
  }

  Future<String> finish() async {
    final socket = _socket;
    final finalResult = _finalResult;
    if (socket == null || finalResult == null) {
      throw const QwenAsrException('语音会话尚未建立');
    }
    final now = DateTime.now().microsecondsSinceEpoch;
    socket.send(jsonEncode({
      'event_id': 'commit_$now',
      'type': 'input_audio_buffer.commit',
    }));
    socket.send(jsonEncode({
      'event_id': 'finish_$now',
      'type': 'session.finish',
    }));
    return finalResult.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () {
        throw const QwenAsrException('语音识别超时，请重试');
      },
    );
  }

  Future<void> cancel() async {
    _closed = true;
    await _subscription?.cancel();
    _subscription = null;
    await _socket?.close();
    _socket = null;
    if (!(_finalResult?.isCompleted ?? true)) {
      _finalResult?.completeError(const QwenAsrException('已取消录音'));
    }
  }

  Future<void> _closePreviousSession() async {
    await _subscription?.cancel();
    _subscription = null;
    await _socket?.close();
    _socket = null;
    _finalResult = null;
    _finalTranscript = '';
    _closed = false;
  }

  void _handleEvent(
    dynamic event, {
    required void Function(String preview) onPreview,
    required void Function(QwenAsrException error) onError,
  }) {
    final parsed = QwenAsrEvent.parse(event);
    switch (parsed.type) {
      case QwenAsrEventType.preview:
        onPreview(parsed.text);
      case QwenAsrEventType.completed:
        _finalTranscript = parsed.text;
        onPreview(_finalTranscript);
      case QwenAsrEventType.failed:
        final failure = QwenAsrException(parsed.errorMessage);
        onError(failure);
        _completeError(failure);
      case QwenAsrEventType.finished:
        _closed = true;
        if (!(_finalResult?.isCompleted ?? true)) {
          finalResultComplete(_finalTranscript);
        }
        unawaited(_socket?.close());
      case QwenAsrEventType.ignored:
        break;
    }
  }

  void finalResultComplete(String text) {
    if (!(_finalResult?.isCompleted ?? true) && text.trim().isNotEmpty) {
      _finalResult!.complete(text.trim());
    }
  }

  void _completeError(QwenAsrException error) {
    if (!(_finalResult?.isCompleted ?? true)) {
      _finalResult!.completeError(error);
    }
  }
}
