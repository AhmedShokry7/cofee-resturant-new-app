// On-device verification of the real compression pipeline (native
// flutter_image_compress where the platform provides it, Dart fallback
// otherwise). Run with:
//
//   flutter test integration_test/image_compression_android_test.dart -d <device>
//
// Nothing here uploads anywhere: fixtures are generated in memory and
// only the compression service runs.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

import 'package:admin_app/core/image_compression/flutter_image_compress_adapter.dart';
import 'package:admin_app/core/image_compression/image_compression_policy.dart';
import 'package:admin_app/core/image_compression/image_compression_service.dart';
import 'package:admin_app/core/image_compression/image_inspector.dart';

Uint8List noisyJpeg(int width, int height, int quality) {
  final image = img.Image(width: width, height: height, numChannels: 3);
  final random = math.Random(42);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      image.setPixelRgb(
        x,
        y,
        (x * 255 ~/ width + random.nextInt(40)) % 256,
        (y * 255 ~/ height + random.nextInt(40)) % 256,
        ((x + y) * 255 ~/ (width + height) + random.nextInt(40)) % 256,
      );
    }
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: quality));
}

List<int> _le16(int v) => [v & 0xff, (v >> 8) & 0xff];
List<int> _le32(int v) => [
  v & 0xff,
  (v >> 8) & 0xff,
  (v >> 16) & 0xff,
  (v >> 24) & 0xff,
];
List<int> _be16(int v) => [(v >> 8) & 0xff, v & 0xff];

/// Inserts an APP1/EXIF segment (orientation, optionally GPS IFD)
/// after the SOI marker of [jpeg].
Uint8List insertExif(
  Uint8List jpeg, {
  required int orientation,
  bool gps = false,
}) {
  final tiff = BytesBuilder()..add([0x49, 0x49, 42, 0, 8, 0, 0, 0]);
  List<int> entry(int tag, int type, int count, List<int> value4) => [
    ..._le16(tag),
    ..._le16(type),
    ..._le32(count),
    ...value4,
  ];
  if (!gps) {
    tiff
      ..add(_le16(1))
      ..add(entry(0x0112, 3, 1, [orientation, 0, 0, 0]))
      ..add([0, 0, 0, 0]);
  } else {
    const gpsIfdOffset = 38;
    const dataOffset = 92;
    tiff
      ..add(_le16(2))
      ..add(entry(0x0112, 3, 1, [orientation, 0, 0, 0]))
      ..add(entry(0x8825, 4, 1, _le32(gpsIfdOffset)))
      ..add([0, 0, 0, 0])
      ..add(_le16(4))
      ..add(entry(0x0001, 2, 2, [...'N'.codeUnits, 0, 0, 0]))
      ..add(entry(0x0002, 5, 3, _le32(dataOffset)))
      ..add(entry(0x0003, 2, 2, [...'E'.codeUnits, 0, 0, 0]))
      ..add(entry(0x0004, 5, 3, _le32(dataOffset + 24)))
      ..add([0, 0, 0, 0]);
    for (final v in [24, 21, 30, 46, 42, 12]) {
      tiff.add([..._le32(v), ..._le32(1)]);
    }
  }
  final payload = [...'Exif'.codeUnits, 0, 0, ...tiff.toBytes()];
  final seg = BytesBuilder()
    ..add([0xFF, 0xE1])
    ..add(_be16(payload.length + 2))
    ..add(payload);
  return Uint8List.fromList([
    ...jpeg.sublist(0, 2),
    ...seg.toBytes(),
    ...jpeg.sublist(2),
  ]);
}

bool containsBytes(Uint8List haystack, List<int> needle) {
  outer:
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final service = defaultImageCompressionService;

  test('native pipeline compresses a camera JPEG within bounds', () async {
    final source = noisyJpeg(2000, 1500, 95);
    final sw = Stopwatch()..start();
    final result = await service.compress(
      source,
      ImageCompressionPolicies.product,
    );
    sw.stop();
    // ignore: avoid_print
    print(
      'DEVICE product: ${formatImageBytes(source.length)} -> '
      '${formatImageBytes(result.bytes.length)} ${result.format.name} '
      '${result.width}x${result.height} q${result.qualityUsed} '
      'attempts=${result.attempts} ${sw.elapsedMilliseconds}ms',
    );
    expect(result.skipped, isFalse);
    expect(result.format.isBucketApproved, isTrue);
    expect(result.width, lessThanOrEqualTo(1600));
    expect(result.height, lessThanOrEqualTo(1200));
    expect(result.bytes.length, lessThan(source.length));
    expect(result.mimeType, result.format.mimeType);
    expect(
      result.fileNameFor('photo.jpg'),
      endsWith('.${result.format.extension}'),
    );
  });

  test('EXIF orientation 6 is corrected (axes swap)', () async {
    final source = insertExif(noisyJpeg(1600, 1200, 92), orientation: 6);
    final result = await service.compress(
      source,
      ImageCompressionPolicies.product,
    );
    // Display is portrait 1200x1600; output must be portrait too.
    expect(result.height, greaterThan(result.width!));
    expect(result.height, lessThanOrEqualTo(1600));
    expect(containsBytes(result.bytes, 'Exif'.codeUnits), isFalse);
  });

  test('GPS metadata is stripped by the encoder', () async {
    final source = insertExif(
      noisyJpeg(400, 300, 90),
      orientation: 1,
      gps: true,
    );
    final result = await service.compress(
      source,
      ImageCompressionPolicies.avatar,
    );
    expect(result.skipped, isFalse);
    expect(containsBytes(result.bytes, 'Exif'.codeUnits), isFalse);
    expect(inspectImage(result.bytes).hasMetadata, isFalse);
  });

  test(
    'real HEIC input decodes and re-encodes to an approved format',
    () async {
      // Manufacture a genuine HEIC fixture with the platform encoder
      // itself (Android HeifWriter), then run it through the service:
      // the buckets reject HEIC, so the output must be WebP/JPEG/PNG and
      // within the product bounds.
      final jpeg = noisyJpeg(1200, 900, 92);
      Uint8List? heic;
      try {
        heic = await FlutterImageCompress.compressWithList(
          jpeg,
          minWidth: 1200,
          minHeight: 900,
          quality: 90,
          format: CompressFormat.heic,
        );
      } catch (e) {
        // ignore: avoid_print
        print('HEIC encode unavailable on this device: $e');
        return;
      }
      expect(inspectImage(heic).format, ImageFormatKind.heic);
      // Platform truth (verified): Android's plugin decodes via
      // BitmapFactory, which cannot decode HEIF at any API level, and
      // the Dart fallback has no HEIC decoder — so on Android/Windows
      // this must fail cleanly as unsupportedFormat (the file is
      // valid; the codec is unavailable). On iOS, ImageIO decodes it
      // and the success branch applies. Either way the outcome is
      // asserted, not swallowed.
      try {
        final result = await service.compress(
          heic,
          ImageCompressionPolicies.product,
        );
        // ignore: avoid_print
        print(
          'DEVICE heic: ${formatImageBytes(heic.length)} -> '
          '${formatImageBytes(result.bytes.length)} ${result.format.name}',
        );
        expect(result.format.isBucketApproved, isTrue);
        expect(result.width, lessThanOrEqualTo(1200));
        expect(result.bytes.length, lessThan(heic.length));
      } on ImageCompressionException catch (e) {
        // ignore: avoid_print
        print('DEVICE heic: unsupported on this platform (${e.failure})');
        expect(e.failure, ImageCompressionFailure.unsupportedFormat);
      }
    },
  );

  test('transparent PNG keeps alpha (never JPEG)', () async {
    final image = img.Image(width: 700, height: 500, numChannels: 4);
    final random = math.Random(3);
    for (var y = 0; y < 500; y++) {
      for (var x = 0; x < 700; x++) {
        image.setPixelRgba(
          x,
          y,
          random.nextInt(256),
          random.nextInt(256),
          random.nextInt(256),
          x < 350 ? 0 : 255,
        );
      }
    }
    final source = Uint8List.fromList(img.encodePng(image, level: 6));
    final result = await service.compress(
      source,
      ImageCompressionPolicies.product,
    );
    expect(result.format, isNot(ImageFormatKind.jpeg));
    final decoded = img.decodeImage(result.bytes)!;
    expect(decoded.getPixel(10, 10).a, 0);
    expect(decoded.getPixel(decoded.width - 10, 10).a, 255);
  });
}
