import 'dart:io';

import 'package:dio/dio.dart' as dio;
import 'package:http_parser/http_parser.dart';
import 'package:journal/models/trip_card_model.dart';
import 'package:journal/request/request.dart';
import 'package:journal/util/trip_image_file_validator.dart';

typedef TripImageUploader = Future<dynamic> Function(dio.FormData formData);

enum TripImageRecognitionErrorType { file, network, server, response }

class TripImageRecognitionException implements Exception {
  final TripImageRecognitionErrorType type;
  final String message;

  const TripImageRecognitionException(this.type, this.message);

  @override
  String toString() => message;
}

class TripImageRecognitionClient {
  final TripImageUploader _uploader;
  bool _inFlight = false;

  TripImageRecognitionClient({TripImageUploader? uploader})
      : _uploader = uploader ??
            ((formData) => HttpRequest.request(
                  Method.post,
                  '/ai/parse',
                  params: formData,
                ));

  Future<TripModel> recognize(File file) async {
    if (_inFlight) {
      throw const TripImageRecognitionException(
        TripImageRecognitionErrorType.server,
        '正在识别图片，请稍候',
      );
    }
    _inFlight = true;

    try {
      TripImageFileInfo info;
      try {
        info = await TripImageFileValidator.validate(file);
      } on TripImageValidationException catch (e) {
        throw TripImageRecognitionException(
          TripImageRecognitionErrorType.file,
          e.message,
        );
      }

      dio.MultipartFile multipart;
      try {
        multipart = await dio.MultipartFile.fromFile(
          file.path,
          filename: 'trip.${info.extension}',
          contentType: MediaType.parse(info.mimeType),
        );
      } catch (_) {
        throw const TripImageRecognitionException(
          TripImageRecognitionErrorType.file,
          '无法读取所选图片，请重新选择',
        );
      }
      final formData = dio.FormData.fromMap({'file': multipart});

      dynamic response;
      try {
        response = await _uploader(formData);
      } catch (_) {
        throw const TripImageRecognitionException(
          TripImageRecognitionErrorType.network,
          '网络连接失败，请检查网络后重试',
        );
      }
      if (response == null) {
        throw const TripImageRecognitionException(
          TripImageRecognitionErrorType.network,
          '网络连接失败，请检查网络后重试',
        );
      }
      if (response is! Map) {
        throw const TripImageRecognitionException(
          TripImageRecognitionErrorType.response,
          '识别结果格式异常，请重试',
        );
      }
      if (response['code'] != 0) {
        final message = response['msg'] ?? response['errorMsg'];
        throw TripImageRecognitionException(
          TripImageRecognitionErrorType.server,
          message is String && message.isNotEmpty ? message : '行程识别失败，请稍后重试',
        );
      }

      final data = response['data'];
      if (data is! Map) {
        throw const TripImageRecognitionException(
          TripImageRecognitionErrorType.response,
          '识别结果格式异常，请重试',
        );
      }
      try {
        final trip = TripModel.fromJson(Map<String, dynamic>.from(data));
        final hasTravelFact = trip.number.isNotEmpty ||
            trip.depCity.isNotEmpty ||
            trip.depDate.isNotEmpty ||
            trip.depTime != '00:00' ||
            trip.arrCity.isNotEmpty ||
            trip.arrTime != '00:00';
        if (!hasTravelFact) {
          throw const FormatException('empty travel draft');
        }
        return trip;
      } catch (_) {
        throw const TripImageRecognitionException(
          TripImageRecognitionErrorType.response,
          '识别结果格式异常，请重试',
        );
      }
    } on TripImageRecognitionException {
      rethrow;
    } finally {
      _inFlight = false;
    }
  }
}
