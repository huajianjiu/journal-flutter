import 'dart:typed_data';

class QwenPcmBuffer {
  final List<Uint8List> _pending = [];
  bool _ready = false;

  void reset() {
    _pending.clear();
    _ready = false;
  }

  void add(Uint8List chunk, void Function(Uint8List chunk) send) {
    if (chunk.isEmpty) return;
    if (_ready) {
      send(chunk);
    } else {
      _pending.add(chunk);
    }
  }

  void markReady(void Function(Uint8List chunk) send) {
    _ready = true;
    for (final chunk in _pending) {
      send(chunk);
    }
    _pending.clear();
  }
}
