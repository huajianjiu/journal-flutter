import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:journal/util/trip_image_file_validator.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('trip-image-validator-');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test('detects supported image signatures from magic bytes', () {
    expect(
      TripImageFileValidator.detectTripImageMimeType(
        Uint8List.fromList([0xFF, 0xD8, 0xFF, 0x00]),
      ),
      'image/jpeg',
    );
    expect(
      TripImageFileValidator.detectTripImageMimeType(
        Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
      ),
      'image/png',
    );
    expect(
      TripImageFileValidator.detectTripImageMimeType(
        Uint8List.fromList('GIF89a'.codeUnits),
      ),
      'image/gif',
    );
    expect(
      TripImageFileValidator.detectTripImageMimeType(
        Uint8List.fromList('RIFF0000WEBP'.codeUnits),
      ),
      'image/webp',
    );
  });

  test('rejects unsupported extension content even when named image', () async {
    final file = File('${tempDir.path}/fake.jpg');
    await file.writeAsString('not-an-image');

    await expectLater(
      TripImageFileValidator.validate(file),
      throwsA(
        isA<TripImageValidationException>().having(
          (error) => error.message,
          'message',
          contains('JPEG、PNG、GIF 或 WebP'),
        ),
      ),
    );
  });

  test('rejects files larger than 10 MiB before upload', () async {
    final file = File('${tempDir.path}/large.jpg');
    final handle = await file.open(mode: FileMode.write);
    await handle.setPosition(maxTripImageBytes);
    await handle.writeByte(0);
    await handle.close();

    await expectLater(
      TripImageFileValidator.validate(file),
      throwsA(
        isA<TripImageValidationException>().having(
          (error) => error.message,
          'message',
          contains('10 MiB'),
        ),
      ),
    );
  });

  test('returns MIME and filename extension for a valid JPEG', () async {
    final file = File('${tempDir.path}/trip.bin');
    await file.writeAsBytes([0xFF, 0xD8, 0xFF, 0x01]);

    final info = await TripImageFileValidator.validate(file);

    expect(info.mimeType, 'image/jpeg');
    expect(info.extension, 'jpg');
    expect(info.size, 4);
  });
}
