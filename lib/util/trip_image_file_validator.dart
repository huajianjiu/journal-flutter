import 'dart:io';
import 'dart:typed_data';

const int maxTripImageBytes = 10 * 1024 * 1024;

class TripImageFileInfo {
  final String mimeType;
  final String extension;
  final int size;

  const TripImageFileInfo({
    required this.mimeType,
    required this.extension,
    required this.size,
  });
}

class TripImageValidationException implements Exception {
  final String message;

  const TripImageValidationException(this.message);

  @override
  String toString() => message;
}

class TripImageFileValidator {
  static Future<TripImageFileInfo> validate(File file) async {
    int size;
    try {
      size = await file.length();
    } on FileSystemException {
      throw const TripImageValidationException('无法读取所选图片，请重新选择');
    }

    if (size == 0) {
      throw const TripImageValidationException('图片内容为空');
    }
    if (size > maxTripImageBytes) {
      throw const TripImageValidationException('图片超过 10 MiB，请压缩后重试');
    }

    Uint8List header;
    try {
      final bytes = await file
          .openRead(0, 12)
          .fold<List<int>>(<int>[], (result, chunk) => result..addAll(chunk));
      header = Uint8List.fromList(bytes);
    } on FileSystemException {
      throw const TripImageValidationException('无法读取所选图片，请重新选择');
    }

    final mimeType = detectTripImageMimeType(header);
    if (mimeType == null) {
      throw const TripImageValidationException('请选择 JPEG、PNG、GIF 或 WebP 图片');
    }

    return TripImageFileInfo(
      mimeType: mimeType,
      extension: switch (mimeType) {
        'image/jpeg' => 'jpg',
        'image/png' => 'png',
        'image/gif' => 'gif',
        'image/webp' => 'webp',
        _ => 'img',
      },
      size: size,
    );
  }

  static String? detectTripImageMimeType(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }
    if (bytes.length >= 6) {
      final signature = String.fromCharCodes(bytes.sublist(0, 6));
      if (signature == 'GIF87a' || signature == 'GIF89a') {
        return 'image/gif';
      }
    }
    if (bytes.length >= 12) {
      final riff = String.fromCharCodes(bytes.sublist(0, 4));
      final webp = String.fromCharCodes(bytes.sublist(8, 12));
      if (riff == 'RIFF' && webp == 'WEBP') {
        return 'image/webp';
      }
    }
    return null;
  }
}
