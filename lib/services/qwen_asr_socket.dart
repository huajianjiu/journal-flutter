abstract class QwenAsrSocket {
  Stream<dynamic> get stream;
  Future<void> get ready;
  void send(String data);
  Future<void> close();
}
