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
  static final QiniuStorageService _instance = QiniuStorageService._internal();
  factory QiniuStorageService() => _instance;
  QiniuStorageService._internal();

  /// 直传用的 dio：不带 baseUrl、不挂拦截器，避免把业务 token 带到七牛域名
  static final Dio _uploadDio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 30),
    sendTimeout: const Duration(seconds: 120),
    receiveTimeout: const Duration(seconds: 120),
    validateStatus: (_) => true,
  ));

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
      final resp =
          await HttpRequest.request(Method.get, "/qiniu/upload-token?prefix=$prefix");
      final data = (resp as Map?)?['data'] as Map?;
      final uploadUrl = data?['uploadUrl'] as String?;
      final publicUrl = data?['url'] as String?;
      if (uploadUrl == null || publicUrl == null) {
        Log().d("获取七牛上传票据失败: $resp");
        if (context != null && context.mounted) {
          JournalToast.dismiss();
          JournalToast.showError(context, "上传失败");
        }
        return null;
      }

      // 2. 读取文件并 PUT 直传
      final bytes = await File(filePath).readAsBytes();
      final result = await _uploadDio.put(
        uploadUrl,
        data: bytes,
        options: Options(headers: {
          'Content-Type': 'image/png',
          'Content-Length': bytes.length,
        }),
      );

      if (context != null && context.mounted) JournalToast.dismiss();

      final status = result.statusCode ?? 0;
      if (status >= 200 && status < 300) {
        Log().d("七牛上传成功: $publicUrl");
        return publicUrl;
      }
      Log().d("七牛上传失败: HTTP $status, body=${result.data}");
      if (context != null && context.mounted) {
        JournalToast.showError(context, "上传失败");
      }
      return null;
    } catch (e) {
      Log().d("七牛上传异常: $e");
      if (context != null && context.mounted) {
        JournalToast.dismiss();
        JournalToast.showError(context, "上传失败");
      }
      return null;
    }
  }
}
