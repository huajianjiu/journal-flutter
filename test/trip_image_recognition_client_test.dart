import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart' as dio;
import 'package:flutter_test/flutter_test.dart';
import 'package:journal/services/trip_image_recognition_client.dart';

void main() {
  late Directory tempDir;
  late File jpeg;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('trip-image-client-');
    jpeg = File('${tempDir.path}/trip.jpg');
    await jpeg.writeAsBytes([0xFF, 0xD8, 0xFF, 0x01]);
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test('returns an editable draft without saving it', () async {
    dio.FormData? uploaded;
    final client = TripImageRecognitionClient(
      uploader: (formData) async {
        uploaded = formData;
        return _successResponse();
      },
    );

    final trip = await client.recognize(jpeg);

    expect(uploaded, isNotNull);
    expect(uploaded!.fields, isEmpty);
    expect(trip.id, isNull);
    expect(trip.indexOrder, isNull);
    expect(trip.number, 'G1234');
    expect(trip.depCity, '上海');
  });

  test('blocks a duplicate upload while the first request is in flight',
      () async {
    final started = Completer<void>();
    final finish = Completer<dynamic>();
    var uploads = 0;
    final client = TripImageRecognitionClient(
      uploader: (formData) {
        uploads++;
        started.complete();
        return finish.future;
      },
    );

    final first = client.recognize(jpeg);
    await started.future;

    await expectLater(
      client.recognize(jpeg),
      throwsA(
        isA<TripImageRecognitionException>()
            .having((e) => e.type, 'type', TripImageRecognitionErrorType.server)
            .having((e) => e.message, 'message', contains('正在识别')),
      ),
    );
    expect(uploads, 1);

    finish.complete(_successResponse());
    expect((await first).number, 'G1234');
  });

  test('distinguishes network failures from recognition failures', () async {
    final networkClient = TripImageRecognitionClient(
      uploader: (formData) async => null,
    );
    final serverClient = TripImageRecognitionClient(
      uploader: (formData) async => {
        'code': 809,
        'msg': '操作过于频繁，请稍后再试',
        'data': null,
      },
    );

    await expectLater(
      networkClient.recognize(jpeg),
      throwsA(
        isA<TripImageRecognitionException>().having(
          (e) => e.type,
          'type',
          TripImageRecognitionErrorType.network,
        ),
      ),
    );
    await expectLater(
      serverClient.recognize(jpeg),
      throwsA(
        isA<TripImageRecognitionException>()
            .having((e) => e.type, 'type', TripImageRecognitionErrorType.server)
            .having((e) => e.message, 'message', contains('过于频繁')),
      ),
    );
  });

  test('rejects malformed response data as a response error', () async {
    final client = TripImageRecognitionClient(
      uploader: (formData) async => {
        'code': 0,
        'data': {
          'type': 'Train',
          'transport': <String, dynamic>{},
          'departure': <String, dynamic>{},
          'arrival': <String, dynamic>{},
        },
      },
    );

    await expectLater(
      client.recognize(jpeg),
      throwsA(
        isA<TripImageRecognitionException>().having(
          (e) => e.type,
          'type',
          TripImageRecognitionErrorType.response,
        ),
      ),
    );
  });
}

Map<String, dynamic> _successResponse() {
  return {
    'code': 0,
    'msg': 'success',
    'data': {
      'id': null,
      'index_order': null,
      'type': 'Train',
      'status': 'Pending',
      'transport': {'number': 'G1234', 'duration': ''},
      'departure': {
        'city': '上海',
        'station_airport': '',
        'time': '08:15',
        'date': '2026-12-20',
        'gate_platform': '',
      },
      'arrival': {
        'city': '北京',
        'station_airport': '',
        'time': '10:33',
        'day_diff': 0,
      },
      'finance': {'seat_class': '', 'seat_detail': ''},
      'meta': {'remark': ''},
    },
  };
}
