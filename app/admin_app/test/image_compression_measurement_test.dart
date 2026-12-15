// Real-codec measurements for the compression pipeline, through the
// pure-Dart fallback encoder (the path that runs on desktop and when the
// native/web plugin cannot encode). Native Android/iOS/Web sizes will
// differ; see docs/performance-optimization/IMAGE_COMPRESSION.md for the
// distinction. Fixtures are generated locally — nothing is uploaded.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:admin_app/core/image_compression/dart_image_adapter.dart';
import 'package:admin_app/core/image_compression/image_compression_policy.dart';
import 'package:admin_app/core/image_compression/image_compression_service.dart';
import 'package:admin_app/core/image_compression/image_inspector.dart';

/// A noisy RGB photograph stand-in: gradients plus per-pixel noise, which
/// is the hard case for compression (flat colours would flatter every
/// encoder and prove nothing about real camera photos).
Uint8List noisyJpeg(int width, int height, int quality) {
  final image = img.Image(width: width, height: height, numChannels: 3);
  final random = math.Random(42);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      image.setPixelRgb(
        x,
        y,
        (x * 255 ~/ width + random.nextInt(48)) % 256,
        (y * 255 ~/ height + random.nextInt(48)) % 256,
        ((x + y) * 255 ~/ (width + height) + random.nextInt(48)) % 256,
      );
    }
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: quality));
}

void main() {
  final service = ImageCompressionService(encoder: dartImageCompressEncode);

  test('product policy: 3000x2250 camera JPEG shrinks within target', () async {
    final source = noisyJpeg(3000, 2250, 95);
    final before = inspectImage(source);
    final rssBefore = ProcessInfo.currentRss;
    final sw = Stopwatch()..start();
    final result = await service.compress(
      source,
      ImageCompressionPolicies.product,
    );
    sw.stop();
    final rssAfter = ProcessInfo.currentRss;
    // ignore: avoid_print
    print(
      'MEASURE product-rss: before=${formatImageBytes(rssBefore)} '
      'after=${formatImageBytes(rssAfter)} '
      'delta=${formatImageBytes(rssAfter - rssBefore)}',
    );

    // Dart fallback cannot write lossy WebP; JPEG is its honest output.
    // Pure noise is harder than any real photograph, so the ladder may
    // legitimately trade dimensions (down to its 0.7 floor) for size:
    // what is pinned is the policy bound, never an upscale, and a result
    // far smaller than the source.
    expect(result.format, ImageFormatKind.jpeg);
    expect(result.width, lessThanOrEqualTo(1600));
    expect(result.width, greaterThanOrEqualTo(1120));
    expect(result.bytes.length, lessThan(source.length));
    expect(
      result.bytes.length,
      lessThanOrEqualTo(ImageCompressionPolicies.product.hardMaxBytes),
    );
    // Duration is reported, not asserted to a bound that would flake on a
    // loaded CI machine; the value is printed for the record.
    // ignore: avoid_print
    print(
      'MEASURE product: ${before.width}x${before.height} '
      '${formatImageBytes(source.length)} -> ${result.width}x${result.height} '
      '${formatImageBytes(result.bytes.length)} '
      '(${result.summary}, q${result.qualityUsed}, '
      '${result.attempts} attempt(s), targetExceeded=${result.targetExceeded}, '
      '${sw.elapsedMilliseconds}ms)',
    );
  });

  test('avatar policy: portrait photo becomes a small square-ish avatar', () async {
    final source = noisyJpeg(1200, 1600, 92);
    final result = await service.compress(
      source,
      ImageCompressionPolicies.avatar,
    );
    expect(result.width, 384);
    expect(result.height, 512);
    expect(result.bytes.length, lessThanOrEqualTo(250 * 1024));
    // ignore: avoid_print
    print(
      'MEASURE avatar: 1200x1600 ${formatImageBytes(source.length)} -> '
      '${result.width}x${result.height} ${formatImageBytes(result.bytes.length)} '
      '(${result.summary})',
    );
  });

  test('banner policy keeps a 1920 long edge', () async {
    final source = noisyJpeg(2400, 1350, 90);
    final result = await service.compress(
      source,
      ImageCompressionPolicies.marketingBanner,
    );
    expect(result.width, lessThanOrEqualTo(1920));
    expect(result.width, greaterThanOrEqualTo(1344));
    // ignore: avoid_print
    print(
      'MEASURE banner: 2400x1350 ${formatImageBytes(source.length)} -> '
      '${result.width}x${result.height} ${formatImageBytes(result.bytes.length)} '
      '(${result.summary})',
    );
  });

  test(
    'transparent PNG stays alpha-capable (never flattened to JPEG)',
    () async {
      final image = img.Image(width: 900, height: 700, numChannels: 4);
      final random = math.Random(3);
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          image.setPixelRgba(
            x,
            y,
            random.nextInt(256),
            random.nextInt(256),
            random.nextInt(256),
            x < 450 ? 0 : 255, // left half fully transparent
          );
        }
      }
      final source = Uint8List.fromList(img.encodePng(image, level: 6));
      final result = await service.compress(
        source,
        ImageCompressionPolicies.product,
      );
      expect(result.format, isNot(ImageFormatKind.jpeg));
      expect(inspectImage(result.bytes).hasAlpha, isTrue);
      // Pixel-level: the transparent half kept alpha 0, opaque kept 255.
      final decoded = img.decodeImage(result.bytes)!;
      expect(decoded.getPixel(10, 10).a, 0);
      expect(decoded.getPixel(decoded.width - 10, 10).a, 255);
      // ignore: avoid_print
      print(
        'MEASURE alpha-png: ${formatImageBytes(source.length)} -> '
        '${formatImageBytes(result.bytes.length)} as ${result.format.name}',
      );
    },
  );

  test(
    'visual quality proxy: PSNR vs same-size reference stays high',
    () async {
      // Smooth photographic gradient (not per-pixel noise, which no
      // lossy codec can retain). EXIF insertion forces one encode at
      // policy quality instead of the skip path.
      final smooth = img.Image(width: 800, height: 600, numChannels: 3);
      for (var y = 0; y < 600; y++) {
        for (var x = 0; x < 800; x++) {
          smooth.setPixelRgb(
            x,
            y,
            x * 255 ~/ 800,
            y * 255 ~/ 600,
            (x + y) * 255 ~/ 1400,
          );
        }
      }
      final source = insertExif(
        Uint8List.fromList(img.encodeJpg(smooth, quality: 95)),
        orientation: 1,
      );
      final result = await service.compress(
        source,
        ImageCompressionPolicies.product,
      );
      expect(result.skipped, isFalse);
      final reference = img.decodeImage(source)!;
      final output = img.decodeImage(result.bytes)!;
      expect(output.width, reference.width);
      expect(output.height, reference.height);
      var mse = 0.0;
      var count = 0;
      for (var y = 0; y < output.height; y += 7) {
        for (var x = 0; x < output.width; x += 7) {
          final a = reference.getPixel(x, y);
          final b = output.getPixel(x, y);
          mse +=
              (a.r.toInt() - b.r.toInt()) * (a.r.toInt() - b.r.toInt()) +
              (a.g.toInt() - b.g.toInt()) * (a.g.toInt() - b.g.toInt()) +
              (a.b.toInt() - b.b.toInt()) * (a.b.toInt() - b.b.toInt());
          count += 3;
        }
      }
      mse /= count;
      final psnr = mse == 0 ? 999.0 : 10 * math.log(65025 / mse) / math.ln10;
      // ignore: avoid_print
      print('MEASURE psnr: ${psnr.toStringAsFixed(1)} dB');
      expect(psnr, greaterThan(32));
    },
  );

  test(
    'isolate fallback encodes when the native path is unavailable',
    () async {
      // Production wiring: fallbackEncoder is the compute-offloaded Dart
      // encoder, so desktop/unsupported platforms never decode on the UI
      // isolate. In this VM test `compute` spawns a real isolate.
      final isoService = ImageCompressionService(
        encoder: (
          Uint8List source, {
          required int targetWidth,
          required int targetHeight,
          required int quality,
          required ImageFormatKind format,
          required int rotateDegrees,
        }) async => throw StateError('no native encoder here'),
        fallbackEncoder: dartImageCompressEncodeIsolate,
      );
      final sw = Stopwatch()..start();
      final result = await isoService.compress(
        noisyJpeg(800, 600, 90),
        ImageCompressionPolicies.product,
      );
      expect(result.format, ImageFormatKind.jpeg);
      expect(result.width, lessThanOrEqualTo(1600));
      // ignore: avoid_print
      print('MEASURE isolate-fallback: ${sw.elapsedMilliseconds}ms');
    },
  );

  test('GPS-carrying compliant JPEG is re-encoded and GPS stripped', () async {
    // 100x80, a few KB: fully compliant except for EXIF GPS. The skip
    // path must NOT preserve it — metadata presence forces one encode.
    final solid = img.Image(width: 100, height: 80, numChannels: 3);
    for (var y = 0; y < 80; y++) {
      for (var x = 0; x < 100; x++) {
        solid.setPixelRgb(x, y, 0x33, 0x66, 0x99);
      }
    }
    final plain = Uint8List.fromList(img.encodeJpg(solid, quality: 90));
    final withGps = insertExif(plain, orientation: 1, gps: true);
    final inspection = inspectImage(withGps);
    expect(inspection.hasMetadata, isTrue);
    expect(inspection.exifOrientation, 1);
    expect(
      withGps.length,
      lessThan(ImageCompressionPolicies.avatar.targetBytes),
    );

    final result = await service.compress(
      withGps,
      ImageCompressionPolicies.avatar,
    );
    expect(result.skipped, isFalse);
    expect(inspectImage(result.bytes).hasMetadata, isFalse);
    expect(_containsBytes(result.bytes, 'Exif'.codeUnits), isFalse);
    expect(result.width, 100);
    expect(result.height, 80);
  });

  test('all eight EXIF orientations decode to upright corners', () async {
    // Quadrant colours: TL red, TR green, BL blue, BR yellow (stored).
    const red = (255, 0, 0),
        green = (0, 255, 0),
        blue = (0, 0, 255),
        yellow = (255, 255, 0);
    final stored = img.Image(width: 64, height: 48);
    for (var y = 0; y < 48; y++) {
      for (var x = 0; x < 64; x++) {
        final (r, g, b) = switch ((x < 32, y < 24)) {
          (true, true) => red,
          (false, true) => green,
          (true, false) => blue,
          _ => yellow,
        };
        stored.setPixelRgb(x, y, r, g, b);
      }
    }
    final encoded = Uint8List.fromList(img.encodeJpg(stored, quality: 95));
    // Expected display corners per EXIF orientation (standard semantics).
    const expected = <int, (int, int, int, int)>{
      // (TL, TR, BL, BR) quadrant indices: 0=R 1=G 2=B 3=Y
      1: (0, 1, 2, 3),
      2: (1, 0, 3, 2),
      3: (3, 2, 1, 0),
      4: (2, 3, 0, 1),
      5: (0, 2, 1, 3),
      6: (2, 0, 3, 1),
      7: (3, 1, 2, 0),
      8: (1, 3, 0, 2),
    };
    const palette = [red, green, blue, yellow];
    String classify(img.Pixel p) {
      var best = -1;
      var bestDist = 1 << 30;
      for (var i = 0; i < 4; i++) {
        final (r, g, b) = palette[i];
        final d =
            (p.r.toInt() - r) * (p.r.toInt() - r) +
            (p.g.toInt() - g) * (p.g.toInt() - g) +
            (p.b.toInt() - b) * (p.b.toInt() - b);
        if (d < bestDist) {
          bestDist = d;
          best = i;
        }
      }
      return '$best';
    }

    final policy = ImageCompressionPolicies.product.copyWith(maxLongEdge: 64);
    for (var orientation = 1; orientation <= 8; orientation++) {
      final src = insertExif(encoded, orientation: orientation);
      final result = await service.compress(src, policy);
      final decoded = img.decodeImage(result.bytes)!;
      final swapped = orientation >= 5;
      expect(
        decoded.width,
        swapped ? 48 : 64,
        reason: 'orientation $orientation width',
      );
      expect(
        decoded.height,
        swapped ? 64 : 48,
        reason: 'orientation $orientation height',
      );
      final corners = [
        classify(decoded.getPixel(6, 6)),
        classify(decoded.getPixel(decoded.width - 7, 6)),
        classify(decoded.getPixel(6, decoded.height - 7)),
        classify(decoded.getPixel(decoded.width - 7, decoded.height - 7)),
      ];
      final (tl, tr, bl, br) = expected[orientation]!;
      expect(corners, [
        '$tl',
        '$tr',
        '$bl',
        '$br',
      ], reason: 'orientation $orientation corners');
    }
  });
}

List<int> _le16(int v) => [v & 0xff, (v >> 8) & 0xff];
List<int> _le32(int v) => [
  v & 0xff,
  (v >> 8) & 0xff,
  (v >> 16) & 0xff,
  (v >> 24) & 0xff,
];
List<int> _be16(int v) => [(v >> 8) & 0xff, v & 0xff];

bool _containsBytes(Uint8List haystack, List<int> needle) {
  outer:
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}

/// Inserts an APP1/EXIF segment (orientation, optionally a GPS IFD with
/// latitude/longitude rationals) right after the SOI marker of [jpeg].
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
    const gpsIfdOffset = 38; // 8 + count(2) + 2*12 + next(4)
    const dataOffset = 92; // gpsIfd + count(2) + 4*12 + next(4)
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
