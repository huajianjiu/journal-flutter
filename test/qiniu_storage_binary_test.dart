import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:journal/util/qiniu_storage.dart';

void main() {
  test('qiniu upload sends the original bytes instead of a JSON int array',
      () async {
    final received = <int>[];
    final contentType = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      contentType.add(request.headers.contentType?.mimeType ?? '');
      received.addAll(await request.fold<List<int>>(
        <int>[],
        (bytes, chunk) => bytes..addAll(chunk),
      ));
      request.response.statusCode = 200;
      await request.response.close();
    });

    final tempDir = await Directory.systemTemp.createTemp('journal-qiniu-test');
    final file = File('${tempDir.path}/avatar.png');
    final bytes = Uint8List.fromList([
      0x89,
      0x50,
      0x4e,
      0x47,
      0x0d,
      0x0a,
      0x1a,
      0x0a,
      0x00,
      0x00,
      0x00,
      0x0d,
    ]);
    await file.writeAsBytes(bytes);
    final service = QiniuStorageService.test(
      uploadDio: Dio(BaseOptions(validateStatus: (_) => true)),
      ticketLoader: (_) async => {
        'data': {
          'uploadUrl': 'http://${server.address.address}:${server.port}/upload',
          'url': 'https://cdn.example.com/avatar.png',
        },
      },
    );

    try {
      final result = await service.uploadFile(
        filePath: file.path,
        userId: 'user',
        prefix: 'avatar',
      );

      expect(result, 'https://cdn.example.com/avatar.png');
      expect(received, bytes);
      expect(contentType, ['image/png']);
    } finally {
      await server.close(force: true);
      await tempDir.delete(recursive: true);
    }
  });
}
