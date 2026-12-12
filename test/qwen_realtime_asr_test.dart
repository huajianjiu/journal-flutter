import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:journal/services/qwen_asr_session_client.dart';
import 'package:journal/services/qwen_asr_socket.dart';
import 'package:journal/services/qwen_realtime_asr_client.dart';

void main() {
  test('parses live preview by joining text and stash', () {
    final event = QwenAsrEvent.parse(jsonEncode({
      'type': 'conversation.item.input_audio_transcription.text',
      'text': '今天',
      'stash': '天气不错',
    }));

    expect(event.type, QwenAsrEventType.preview);
    expect(event.text, '今天天气不错');
  });

  test('parses final transcript and failures', () {
    final completed = QwenAsrEvent.parse(jsonEncode({
      'type': 'conversation.item.input_audio_transcription.completed',
      'transcript': '午餐二十元',
    }));
    final failed = QwenAsrEvent.parse(jsonEncode({
      'type': 'error',
      'error': {'message': '音频格式错误'},
    }));

    expect(completed.type, QwenAsrEventType.completed);
    expect(completed.text, '午餐二十元');
    expect(failed.type, QwenAsrEventType.failed);
    expect(failed.errorMessage, '音频格式错误');
  });

  test('opens manual session, streams PCM and returns final text', () async {
    final socket = _FakeSocket();
    final previews = <String>[];
    final errors = <String>[];
    final client = QwenRealtimeAsrClient(
      sessionClient: QwenAsrSessionClient(
        fetcher: () async => {
          'code': 0,
          'data': {
            'token': 'st-test',
            'expiresAt': 123,
            'wsUrl': 'wss://example/realtime',
            'model': 'qwen3-asr-flash-realtime',
          },
        },
      ),
      connector: (uri, {required headers}) {
        socket.headers = headers;
        return socket;
      },
    );

    await client.connect(
      onPreview: previews.add,
      onError: (error) => errors.add(error.message),
    );

    final update = jsonDecode(socket.sent.first) as Map;
    expect(update['type'], 'session.update');
    expect(update['session']['turn_detection'], isNull);
    expect(socket.headers['Authorization'], 'Bearer st-test');

    client.appendPcm(Uint8List.fromList([1, 2, 3]));
    final audioEvent = jsonDecode(socket.sent.last) as Map;
    expect(audioEvent['type'], 'input_audio_buffer.append');
    expect(audioEvent['audio'], base64Encode([1, 2, 3]));

    socket.add(jsonEncode({
      'type': 'conversation.item.input_audio_transcription.text',
      'text': '午餐',
      'stash': '二十元',
    }));
    await Future<void>.delayed(Duration.zero);
    expect(previews.last, '午餐二十元');

    final finalResult = client.finish();
    socket.add(jsonEncode({
      'type': 'conversation.item.input_audio_transcription.completed',
      'transcript': '午餐二十元',
    }));
    socket.add(jsonEncode({'type': 'session.finished'}));

    expect(await finalResult, '午餐二十元');
    expect(errors, isEmpty);
    expect(
      socket.sent.where((event) => event.contains('input_audio_buffer.commit')),
      hasLength(1),
    );
  });

  test('client can be reused for a second realtime session', () async {
    final sockets = <_FakeSocket>[];
    final client = QwenRealtimeAsrClient(
      sessionClient: QwenAsrSessionClient(
        fetcher: () async => {
          'code': 0,
          'data': {
            'token': 'st-test',
            'expiresAt': 123,
            'wsUrl': 'wss://example/realtime',
            'model': 'qwen3-asr-flash-realtime',
          },
        },
      ),
      connector: (uri, {required headers}) {
        final socket = _FakeSocket()..headers = headers;
        sockets.add(socket);
        return socket;
      },
    );

    for (var index = 0; index < 2; index++) {
      await client.connect(
        onPreview: (_) {},
        onError: (error) => fail(error.message),
      );
      client.appendPcm(Uint8List.fromList([index + 1]));
      final result = client.finish();
      sockets[index].add(jsonEncode({
        'type': 'conversation.item.input_audio_transcription.completed',
        'transcript': '第${index + 1}次',
      }));
      sockets[index].add(jsonEncode({'type': 'session.finished'}));
      expect(await result, '第${index + 1}次');
      await client.cancel();
    }

    expect(sockets, hasLength(2));
    expect(sockets[1].sent.first, contains('session.update'));
    expect(
      sockets[1]
          .sent
          .where((event) => event.contains('input_audio_buffer.append')),
      hasLength(1),
    );
  });
}

class _FakeSocket implements QwenAsrSocket {
  final StreamController<dynamic> _controller = StreamController<dynamic>();
  final List<String> sent = [];
  Map<String, String> headers = {};

  @override
  Future<void> get ready => Future<void>.value();

  @override
  Stream<dynamic> get stream => _controller.stream;

  void add(dynamic event) => _controller.add(event);

  @override
  void send(String data) => sent.add(data);

  @override
  Future<void> close() => _controller.close();
}
