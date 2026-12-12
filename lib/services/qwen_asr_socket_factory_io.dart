import 'package:web_socket_channel/io.dart';

import 'qwen_asr_socket.dart';

QwenAsrSocket createQwenAsrSocket(
  Uri uri, {
  required Map<String, String> headers,
}) {
  return _IoQwenAsrSocket(
    IOWebSocketChannel.connect(uri, headers: headers),
  );
}

class _IoQwenAsrSocket implements QwenAsrSocket {
  _IoQwenAsrSocket(this._channel);

  final IOWebSocketChannel _channel;

  @override
  Stream<dynamic> get stream => _channel.stream;

  @override
  Future<void> get ready => _channel.ready;

  @override
  void send(String data) => _channel.sink.add(data);

  @override
  Future<void> close() => _channel.sink.close();
}
