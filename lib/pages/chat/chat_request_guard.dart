class ChatRequestGuard {
  ChatRequestGuard({
    this.duplicateWindow = const Duration(milliseconds: 800),
  });

  final Duration duplicateWindow;

  int _sequence = 0;
  String? _lastText;
  DateTime? _lastSubmittedAt;

  int begin(String rawText, {DateTime? now}) {
    final text = rawText.trim();
    if (text.isEmpty) return -1;

    final submittedAt = now ?? DateTime.now();
    final lastSubmittedAt = _lastSubmittedAt;
    if (text == _lastText &&
        lastSubmittedAt != null &&
        submittedAt.difference(lastSubmittedAt) < duplicateWindow) {
      return -1;
    }

    _lastText = text;
    _lastSubmittedAt = submittedAt;
    return ++_sequence;
  }

  bool isCurrent(int sequence) => sequence == _sequence;

  void invalidate() {
    _sequence++;
  }
}

bool shouldFallbackToChat(int code, String message) {
  return code == 405 && message == '信息提取失败';
}
