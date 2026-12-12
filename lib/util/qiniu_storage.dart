import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:journal/components/journal_toast.dart';
import 'package:journal/core/log.dart';
import 'package:journal/request/request.dart';

/// 七牛云上传（服务端签预签名 URL，客户端 PUT 直传）。
///
/// 后端 `/qiniu/upload-token` 返回：
///   { uploadUrl, method: 'PUT', key, url, expireAt }
/// 对象键由服务端生成（`journal/<prefix>/<userId>/<uuid>.png`），
/// 客户端只能决定 prefix，不能自己拼 key。
///
/// 注意：这里的上传域名是七牛的 S3 兼容端点，必须用原始字节 PUT，
/// 不能用 uploadToken + multipart 表单那一套。
class QiniuStorageService {
  static final QiniuStorageService _instance = QiniuStorageService._();
  factory QiniuStorageService() => _instance;
  QiniuStorageService._({
    Dio? uploadDio,
    QiniuTicketLoader? ticketLoader,
    QiniuUploadLogger? logger,
  })  : _uploadDio = uploadDio ?? _createUploadDio(),
        _ticketLoader = ticketLoader ?? _loadTicket,
        _logger = logger ?? Log().d;

  @visibleForTesting
  factory QiniuStorageService.test({
    required Dio uploadDio,
    required QiniuTicketLoader ticketLoader,
    QiniuUploadLogger? logger,
  }) {
    return QiniuStorageService._(
      uploadDio: uploadDio,
      ticketLoader: ticketLoader,
      logger: logger ?? (_) {},
    );
  }

  /// 直传用的 dio：不带 baseUrl、不挂拦截器，避免把业务 token 带到七牛域名
  /// 注意：本项目是 dio 4.x，超时参数是毫秒 int 而不是 Duration
  final Dio _uploadDio;
  final QiniuTicketLoader _ticketLoader;
  final QiniuUploadLogger _logger;

  static Dio _createUploadDio() {
    return Dio(BaseOptions(
      connectTimeout: 30000,
      sendTimeout: 120000,
      receiveTimeout: 120000,
      validateStatus: (_) => true,
    ));
  }

  static Future<dynamic> _loadTicket(String prefix) {
    return HttpRequest.request(
      Method.get,
      "/qiniu/upload-token?prefix=$prefix",
    );
  }

  /// 通用上传方法
  /// 返回: 成功返回 CDN 公开地址，失败返回 null
  Future<String?> uploadFile({
    required String filePath,
    required String userId,
    String prefix = "common",
    BuildContext? context, // 传入 Context 用于显示 Loading，可空
  }) async {
    if (context != null && context.mounted) {
      JournalToast.showLoading(context, text: "上传中");
    }

    try {
      // 1. 取上传票据
      final resp = await _ticketLoader(prefix);
      final data = (resp as Map?)?['data'] as Map?;
      final uploadUrl = data?['uploadUrl'] as String?;
      final publicUrl = data?['url'] as String?;
      if (uploadUrl == null || publicUrl == null) {
        _logger("获取七牛上传票据失败: $resp");
        if (context != null && context.mounted) {
          JournalToast.dismiss();
          JournalToast.showError(context, "上传失败");
        }
        return null;
      }

      // 2. 读取文件并 PUT 直传
      final file = File(filePath);
      final bytes = await file.readAsBytes();
      final contentType = _contentTypeForPath(filePath);
      final result = await _uploadDio.put(
        uploadUrl,
        // Dio 4 会把普通 List/Uint8List 经过默认 transformer 转成字符串；
        // 使用 Stream<List<int>> 才会按原始二进制发送。
        data: Stream<List<int>>.value(bytes),
        options: Options(
          contentType: contentType,
          headers: {'Content-Length': bytes.length},
        ),
      );

      if (context != null && context.mounted) JournalToast.dismiss();

      final status = result.statusCode ?? 0;
      if (status >= 200 && status < 300) {
        _logger("七牛上传成功: $publicUrl");
        return publicUrl;
      }
      _logger("七牛上传失败: HTTP $status, body=${result.data}");
      if (context != null && context.mounted) {
        JournalToast.showError(context, "上传失败");
      }
      return null;
    } catch (e) {
      _logger("七牛上传异常: $e");
      if (context != null && context.mounted) {
        JournalToast.dismiss();
        JournalToast.showError(context, "上传失败");
      }
      return null;
    }
  }

  static String _contentTypeForPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }
}

typedef QiniuTicketLoader = Future<dynamic> Function(String prefix);
typedef QiniuUploadLogger = void Function(String message);
