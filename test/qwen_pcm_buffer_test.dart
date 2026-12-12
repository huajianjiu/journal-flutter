import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:journal/services/qwen_pcm_buffer.dart';

void main() {
  test('buffers the first speech until the realtime session is ready', () {
    final buffer = QwenPcmBuffer();
    final sent = <List<int>>[];

    buffer.add(Uint8List.fromList([1, 2]), sent.add);
    buffer.add(Uint8List.fromList([3, 4]), sent.add);
    expect(sent, isEmpty);

    buffer.markReady(sent.add);
    expect(sent, [
      [1, 2],
      [3, 4],
    ]);

    buffer.add(Uint8List.fromList([5]), sent.add);
    expect(sent.last, [5]);
  });

  test('reset discards audio from a cancelled session', () {
    final buffer = QwenPcmBuffer();
    final sent = <List<int>>[];

    buffer.add(Uint8List.fromList([1]), sent.add);
    buffer.reset();
    buffer.markReady(sent.add);

    expect(sent, isEmpty);
  });
}
