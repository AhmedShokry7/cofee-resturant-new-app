// Centralized image compression pipeline.
//
// The encoder is faked with header-valid synthetic bytes: the service's
// contract (inspect → skip → ladder → verify) is what is pinned here, not
// any platform codec. Real-codec measurements live in the admin app's
// Dart-fallback measurement test, and on-device native sizes are reported
// in docs/performance-optimization/IMAGE_COMPRESSION.md.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/image_compression/image_compression_policy.dart';
import 'package:new_coffee/core/image_compression/image_compression_service.dart';
import 'package:new_coffee/core/image_compression/image_inspector.dart';

/// Minimal PNG: signature + IHDR (+ optional iCCP for the metadata case),
/// zero-padded to [totalSize]. The inspector reads headers only.
Uint8List pngFixture({
  required int width,
  required int height,
  int colorType = 2,
  bool withIccp = false,
  String? extraChunkType,
  int totalSize = 64,
}) {
  final b = BytesBuilder()
    ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    ..add(_be32(13))
    ..add('IHDR'.codeUnits)
    ..add(_be32(width))
    ..add(_be32(height))
    ..add([8, colorType, 0, 0, 0])
    ..add([0, 0, 0, 0]);
  if (withIccp) {
    b
      ..add(_be32(4))
      ..add('iCCP'.codeUnits)
      ..add([0, 0, 0, 0])
      ..add([0, 0, 0, 0]);
  }
  if (extraChunkType != null) {
    b
      ..add(_be32(4))
      ..add(extraChunkType.codeUnits)
      ..add([0, 0, 0, 0])
      ..add([0, 0, 0, 0]);
  }
  final bytes = b.toBytes();
  if (bytes.length >= totalSize) return bytes;
  return Uint8List.fromList([
    ...bytes,
    ...List.filled(totalSize - bytes.length, 0),
  ]);
}

List<int> _be32(int v) => [
  (v >> 24) & 0xff,
  (v >> 16) & 0xff,
  (v >> 8) & 0xff,
  v & 0xff,
];
List<int> _be16(int v) => [(v >> 8) & 0xff, v & 0xff];

/// Minimal JPEG: SOI, optional APP1/EXIF orientation, SOF0, EOI.
Uint8List jpegFixture({
  required int width,
  required int height,
  int? orientation,
  bool withGpsExif = false,
  bool withApp0 = false,
  bool withApp2 = false,
  int totalSize = 64,
}) {
  final b = BytesBuilder()..add([0xFF, 0xD8]);
  if (withApp2) {
    // APP2 ICC profile segment (color, not privacy-sensitive).
    b
      ..add([0xFF, 0xE2])
      ..add(_be16(6))
      ..add([...'ICC_'.codeUnits, 0]);
  }
  if (withApp0) {
    // JFIF APP0: benign identifier header, present in encoder output.
    b
      ..add([0xFF, 0xE0])
      ..add(_be16(16))
      ..add([...'JFIF'.codeUnits, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0]);
  }
  if (orientation != null || withGpsExif) {
    // TIFF: little-endian, magic 42, IFD at offset 8, one orientation entry.
    final tiff = BytesBuilder()
      ..add([0x49, 0x49, 42, 0, 8, 0, 0, 0])
      ..add([1, 0])
      ..add([
        0x12, 0x01, // tag 0x0112 little-endian
        3, 0, // type SHORT
        1, 0, 0, 0, // count
        orientation ?? 1, 0, 0, 0, // value
      ])
      ..add([0, 0, 0, 0]);
    final payload = [...'Exif'.codeUnits, 0, 0, ...tiff.toBytes()];
    b
      ..add([0xFF, 0xE1])
      ..add(_be16(payload.length + 2))
      ..add(payload);
  }
  b
    ..add([0xFF, 0xC0])
    ..add(_be16(17))
    ..add([8])
    ..add(_be16(height))
    ..add(_be16(width))
    ..add([3, 1, 0x22, 0, 2, 0x11, 1, 3, 0x11, 1])
    ..add([0xFF, 0xD9]);
  final bytes = b.toBytes();
  if (bytes.length >= totalSize) return bytes;
  // Padding after EOI is ignored by header inspection (and by decoders
  // that stop at the real end of stream for our fake purposes).
  return Uint8List.fromList([
    ...bytes,
    ...List.filled(totalSize - bytes.length, 0),
  ]);
}

Uint8List webpFixture({
  required int width,
  required int height,
  bool alpha = false,
  bool withExifChunk = false,
  bool withIccpChunk = false,
  int totalSize = 64,
}) {
  List<int> le24(int v) => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff];
  // VP8X payload is exactly 10 bytes: flags(1) + reserved(3) +
  // canvas width-1 (3) + canvas height-1 (3). Chunk-size accounting
  // in the inspector depends on this being exact.
  final chunk = BytesBuilder()
    ..add([alpha ? 0x10 : 0x00, 0, 0, 0])
    ..add(le24(width - 1))
    ..add(le24(height - 1));
  final chunkBytes = chunk.toBytes();
  final riffSize = 4 + 4 + 4 + chunkBytes.length;
  final b = BytesBuilder()
    ..add('RIFF'.codeUnits)
    ..add([
      riffSize & 0xff,
      (riffSize >> 8) & 0xff,
      (riffSize >> 16) & 0xff,
      (riffSize >> 24) & 0xff,
    ])
    ..add('WEBP'.codeUnits)
    ..add('VP8X'.codeUnits)
    ..add([chunkBytes.length & 0xff, (chunkBytes.length >> 8) & 0xff, 0, 0])
    ..add(chunkBytes);
  for (final (type, enabled) in [
    ('EXIF', withExifChunk),
    ('ICCP', withIccpChunk),
  ]) {
    if (!enabled) continue;
    b
      ..add(type.codeUnits)
      ..add([4, 0, 0, 0])
      ..add([0, 0, 0, 0]);
  }
  final bytes = b.toBytes();
  if (bytes.length >= totalSize) return bytes;
  return Uint8List.fromList([
    ...bytes,
    ...List.filled(totalSize - bytes.length, 0),
  ]);
}

Uint8List gifFixture({int width = 100, int height = 80, int totalSize = 32}) {
  final b = BytesBuilder()
    ..add('GIF89a'.codeUnits)
    ..add([
      width & 0xff,
      (width >> 8) & 0xff,
      height & 0xff,
      (height >> 8) & 0xff,
      0,
      0,
      0,
    ]);
  final bytes = b.toBytes();
  if (bytes.length >= totalSize) return bytes;
  return Uint8List.fromList([
    ...bytes,
    ...List.filled(totalSize - bytes.length, 0),
  ]);
}

Uint8List heicFixture({
  required int width,
  required int height,
  int totalSize = 128,
}) {
  final b = BytesBuilder()
    ..add(_be32(24))
    ..add('ftyp'.codeUnits)
    ..add('heic'.codeUnits)
    ..add(_be32(0))
    ..add('heic'.codeUnits)
    ..add('mif1'.codeUnits)
    ..add(_be32(20))
    ..add('ispe'.codeUnits)
    ..add([0, 0, 0, 0])
    ..add([0, 0, 0, 0])
    ..add(_be32(width))
    ..add(_be32(height));
  final bytes = b.toBytes();
  if (bytes.length >= totalSize) return bytes;
  return Uint8List.fromList([
    ...bytes,
    ...List.filled(totalSize - bytes.length, 0),
  ]);
}

/// Records every call and answers with header-valid bytes of the
/// requested format/dimensions, sized by a deterministic formula so the
/// ladder's size pressure is predictable.
class FakeEncoder {
  FakeEncoder({
    this.sizeFor,
    this.failFormats = const {},
    this.delay = Duration.zero,
  });

  final int Function(int w, int h, int quality, ImageFormatKind format)?
  sizeFor;
  final Set<ImageFormatKind> failFormats;
  final Duration delay;

  final calls =
      <
        ({Uint8List source, int w, int h, int q, ImageFormatKind f, int rotate})
      >[];
  var concurrent = 0;
  var maxConcurrent = 0;

  Future<Uint8List> call(
    Uint8List source, {
    required int targetWidth,
    required int targetHeight,
    required int quality,
    required ImageFormatKind format,
    required int rotateDegrees,
  }) async {
    calls.add((
      source: source,
      w: targetWidth,
      h: targetHeight,
      q: quality,
      f: format,
      rotate: rotateDegrees,
    ));
    concurrent++;
    if (concurrent > maxConcurrent) maxConcurrent = concurrent;
    try {
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (failFormats.contains(format)) throw StateError('no $format here');
      final size =
          sizeFor?.call(targetWidth, targetHeight, quality, format) ??
          ((targetWidth * targetHeight * quality) / 4000).round().clamp(
            2048,
            1 << 30,
          );
      return switch (format) {
        ImageFormatKind.png => pngFixture(
          width: targetWidth,
          height: targetHeight,
          colorType: 6,
          totalSize: size,
        ),
        ImageFormatKind.webp => webpFixture(
          width: targetWidth,
          height: targetHeight,
          totalSize: size,
        ),
        _ => jpegFixture(
          width: targetWidth,
          height: targetHeight,
          totalSize: size,
        ),
      };
    } finally {
      concurrent--;
    }
  }
}

bool _isFailure(Object? e, ImageCompressionFailure f) =>
    e is ImageCompressionException && e.failure == f;

void main() {
  group('inspection', () {
    test('reads PNG, JPEG+EXIF, WebP, GIF, HEIC headers', () {
      final png = inspectImage(pngFixture(width: 17, height: 9, colorType: 6));
      expect(png.format, ImageFormatKind.png);
      expect(png.width, 17);
      expect(png.hasAlpha, isTrue);

      final jpg = inspectImage(
        jpegFixture(width: 4000, height: 3000, orientation: 6),
      );
      expect(jpg.format, ImageFormatKind.jpeg);
      expect(jpg.exifOrientation, 6);
      expect(jpg.displayWidth, 3000);
      expect(jpg.displayHeight, 4000);
      expect(jpg.hasMetadata, isTrue);

      final webp = inspectImage(
        webpFixture(width: 320, height: 200, alpha: true),
      );
      expect(webp.format, ImageFormatKind.webp);
      expect(webp.width, 320);
      expect(webp.hasAlpha, isTrue);

      final gif = inspectImage(gifFixture(width: 100, height: 80));
      expect(gif.format, ImageFormatKind.gif);
      expect(gif.width, 100);

      final heic = inspectImage(heicFixture(width: 4032, height: 3024));
      expect(heic.format, ImageFormatKind.heic);
      expect(heic.width, 4032);
      expect(heic.height, 3024);
    });

    test('sensitive vs color metadata classification', () {
      // PNG iCCP: color only.
      final icc = inspectImage(
        pngFixture(width: 10, height: 10, withIccp: true),
      );
      expect(icc.hasColorProfile, isTrue);
      expect(icc.hasSensitiveMetadata, isFalse);
      expect(icc.hasMetadata, isTrue);
      // PNG tEXt: sensitive (may carry GPS/text clues).
      final text = inspectImage(
        pngFixture(width: 10, height: 10, extraChunkType: 'tEXt'),
      );
      expect(text.hasSensitiveMetadata, isTrue);
      // WebP EXIF/XMP chunks sensitive, ICCP color-only.
      final webpExif = inspectImage(
        webpFixture(width: 10, height: 10, withExifChunk: true),
      );
      expect(webpExif.hasSensitiveMetadata, isTrue);
      expect(webpExif.width, 10);
      final webpIcc = inspectImage(
        webpFixture(width: 10, height: 10, withIccpChunk: true),
      );
      expect(webpIcc.hasColorProfile, isTrue);
      expect(webpIcc.hasSensitiveMetadata, isFalse);
      // JPEG APP2 ICC: color only; APP1 EXIF: sensitive.
      final jpgIcc = inspectImage(
        jpegFixture(width: 10, height: 10, withApp2: true),
      );
      expect(jpgIcc.hasColorProfile, isTrue);
      expect(jpgIcc.hasSensitiveMetadata, isFalse);
      final jpgExif = inspectImage(
        jpegFixture(width: 10, height: 10, orientation: 1),
      );
      expect(jpgExif.hasSensitiveMetadata, isTrue);
      expect(jpgExif.hasColorProfile, isFalse);
    });
  });

  group('skip and pass-through', () {
    test(
      'already-compliant image is returned untouched, encoder unused',
      () async {
        final fake = FakeEncoder();
        final service = ImageCompressionService(encoder: fake.call);
        final source = jpegFixture(
          width: 800,
          height: 600,
          totalSize: 50 * 1024,
        );
        final result = await service.compress(
          source,
          ImageCompressionPolicies.product,
        );
        expect(result.skipped, isTrue);
        expect(result.bytes, same(source));
        expect(fake.calls, isEmpty);
        expect(result.mimeType, 'image/jpeg');
        expect(result.extension, 'jpg');
      },
    );

    test('GIF is an excluded type: passed through, never re-encoded', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      final source = gifFixture(totalSize: 100 * 1024);
      final result = await service.compress(
        source,
        ImageCompressionPolicies.product,
      );
      expect(result.skipped, isTrue);
      expect(result.format, ImageFormatKind.gif);
      expect(fake.calls, isEmpty);
    });

    test(
      'APP0-only JPEG (no EXIF) skips: JFIF header is not metadata',
      () async {
        // Regression guard for the repository final gate: picker/encoder
        // JPEG output carries a JFIF APP0 segment. If that counted as
        // metadata, every already-optimized avatar would be recompressed.
        final fake = FakeEncoder();
        final service = ImageCompressionService(encoder: fake.call);
        final source = jpegFixture(
          width: 480,
          height: 480,
          withApp0: true,
          totalSize: 60 * 1024,
        );
        expect(inspectImage(source).hasMetadata, isFalse);
        final result = await service.compress(
          source,
          ImageCompressionPolicies.avatar,
        );
        expect(result.skipped, isTrue);
        expect(fake.calls, isEmpty);
      },
    );

    test(
      'tiny unparseable bytes pass through within limits (legacy)',
      () async {
        final fake = FakeEncoder();
        final service = ImageCompressionService(encoder: fake.call);
        final source = Uint8List.fromList([1, 2, 3]);
        final result = await service.compress(
          source,
          ImageCompressionPolicies.avatar,
        );
        expect(result.skipped, isTrue);
        expect(result.bytes, same(source));
      },
    );

    test('strict policy rejects unparseable input', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      final policy = ImageCompressionPolicies.avatar.copyWith(
        passThroughUnparseableWithinLimits: false,
      );
      await expectLater(
        service.compress(Uint8List.fromList([1, 2, 3, 4]), policy),
        throwsA(
          predicate(
            (Object? e) =>
                _isFailure(e, ImageCompressionFailure.unsupportedFormat),
          ),
        ),
      );
    });
  });

  group('target dimensions', () {
    test('landscape and portrait keep aspect, long edge capped', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      await service.compress(
        jpegFixture(width: 4000, height: 2000, totalSize: 900 * 1024),
        ImageCompressionPolicies.product,
      );
      expect(fake.calls.first.w, 1600);
      expect(fake.calls.first.h, 800);

      fake.calls.clear();
      await service.compress(
        jpegFixture(width: 2000, height: 4000, totalSize: 900 * 1024),
        ImageCompressionPolicies.product,
      );
      expect(fake.calls.first.w, 800);
      expect(fake.calls.first.h, 1600);
    });

    test('never upscales a smaller source', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      // Over the 150KB avatar target but under the edge cap: dims stay.
      await service.compress(
        jpegFixture(width: 320, height: 240, totalSize: 200 * 1024),
        ImageCompressionPolicies.avatar,
      );
      expect(fake.calls.first.w, 320);
      expect(fake.calls.first.h, 240);
    });

    test(
      'EXIF orientation 6 swaps target axes and requests 90° rotation',
      () async {
        final fake = FakeEncoder();
        final service = ImageCompressionService(encoder: fake.call);
        await service.compress(
          jpegFixture(
            width: 3000,
            height: 4000,
            orientation: 6,
            totalSize: 900 * 1024,
          ),
          ImageCompressionPolicies.product,
        );
        // Display is 4000x3000, so the capped target is 1600x1200.
        expect(fake.calls.first.w, 1600);
        expect(fake.calls.first.h, 1200);
        expect(fake.calls.first.rotate, 90);
      },
    );

    test(
      'HEIC input is decoded and re-encoded to an approved format',
      () async {
        final fake = FakeEncoder();
        final service = ImageCompressionService(encoder: fake.call);
        final result = await service.compress(
          heicFixture(width: 4032, height: 3024, totalSize: 3000 * 1024),
          ImageCompressionPolicies.product,
        );
        expect(fake.calls.first.w, 1600);
        expect(fake.calls.first.h, 1200);
        expect(result.format.isBucketApproved, isTrue);
        expect(result.extension, isNot('heic'));
      },
    );
  });

  group('format chain', () {
    test('transparent PNG is never offered JPEG', () async {
      final fake = FakeEncoder(
        sizeFor: (_, _, _, f) =>
            f == ImageFormatKind.webp ? 900 * 1024 : 100 * 1024,
      );
      final service = ImageCompressionService(encoder: fake.call);
      final result = await service.compress(
        pngFixture(
          width: 1200,
          height: 900,
          colorType: 6,
          totalSize: 800 * 1024,
        ),
        ImageCompressionPolicies.product,
      );
      expect(
        fake.calls.map((c) => c.f),
        everyElement(isNot(ImageFormatKind.jpeg)),
      );
      expect(result.format, anyOf(ImageFormatKind.webp, ImageFormatKind.png));
    });

    test('WebP failure falls back to JPEG within the same attempt', () async {
      final fake = FakeEncoder(failFormats: {ImageFormatKind.webp});
      final service = ImageCompressionService(encoder: fake.call);
      final result = await service.compress(
        jpegFixture(width: 2000, height: 1500, totalSize: 700 * 1024),
        ImageCompressionPolicies.product,
      );
      expect(result.format, ImageFormatKind.jpeg);
      expect(result.mimeType, 'image/jpeg');
      expect(result.fileNameFor('photo.png'), 'photo.jpg');
      expect(fake.calls.map((c) => c.f), [
        ImageFormatKind.webp,
        ImageFormatKind.jpeg,
      ]);
    });

    test('fallback encoder is used when the primary cannot encode', () async {
      final primary = FakeEncoder(
        failFormats: {
          ImageFormatKind.webp,
          ImageFormatKind.jpeg,
          ImageFormatKind.png,
        },
      );
      final fallback = FakeEncoder();
      final service = ImageCompressionService(
        encoder: primary.call,
        fallbackEncoder: fallback.call,
      );
      final result = await service.compress(
        jpegFixture(width: 2000, height: 1500, totalSize: 700 * 1024),
        ImageCompressionPolicies.product,
      );
      expect(result.format, ImageFormatKind.webp); // fallback answers WebP
      expect(fallback.calls, isNotEmpty);
    });
  });

  group('ladder', () {
    test(
      'bounded attempts, always from the original, quality steps down',
      () async {
        final fake = FakeEncoder(
          sizeFor: (w, h, q, f) => 900 * 1024,
        ); // never fits 400KB
        final service = ImageCompressionService(encoder: fake.call);
        final source = jpegFixture(
          width: 4000,
          height: 3000,
          totalSize: 2000 * 1024,
        );
        final result = await service.compress(
          source,
          ImageCompressionPolicies.product,
        );
        expect(
          result.attempts,
          lessThanOrEqualTo(ImageCompressionPolicies.product.maxAttempts),
        );
        expect(fake.calls.length, result.attempts);
        expect(fake.calls.every((c) => identical(c.source, source)), isTrue);
        final qualities = fake.calls.map((c) => c.q).toList();
        expect(qualities.first, ImageCompressionPolicies.product.quality);
        for (var i = 1; i < qualities.length; i++) {
          expect(qualities[i], lessThanOrEqualTo(qualities[i - 1]));
        }
        expect(result.targetExceeded, isTrue);
        expect(result.bytes.length, lessThan(source.length));
      },
    );

    test('receipt policy never drops below its quality floor', () async {
      final fake = FakeEncoder(sizeFor: (_, _, _, _) => 4000 * 1024);
      final service = ImageCompressionService(encoder: fake.call);
      final source = jpegFixture(
        width: 4000,
        height: 3000,
        totalSize: 4500 * 1024,
      );
      final result = await service.compress(
        source,
        ImageCompressionPolicies.receipt,
      );
      expect(
        fake.calls.map((c) => c.q),
        everyElement(greaterThanOrEqualTo(75)),
      );
      expect(result.targetExceeded, isTrue);
      expect(
        result.bytes.length,
        lessThanOrEqualTo(ImageCompressionPolicies.receipt.hardMaxBytes),
      );
    });

    test(
      'encode larger than a compliant original keeps the original',
      () async {
        final fake = FakeEncoder(sizeFor: (_, _, _, _) => 600 * 1024);
        final service = ImageCompressionService(encoder: fake.call);
        // 500KB source: over the 400KB target, dimensions fine, no metadata.
        final source = jpegFixture(
          width: 1200,
          height: 900,
          totalSize: 500 * 1024,
        );
        final result = await service.compress(
          source,
          ImageCompressionPolicies.product,
        );
        expect(result.skipped, isTrue);
        expect(result.bytes, same(source));
      },
    );

    test(
      'encoder failure with metadata-carrying original is refused',
      () async {
        final fake = FakeEncoder(
          failFormats: {
            ImageFormatKind.webp,
            ImageFormatKind.png,
            ImageFormatKind.jpeg,
          },
        );
        final service = ImageCompressionService(encoder: fake.call);
        final source = pngFixture(
          width: 800,
          height: 600,
          extraChunkType: 'tEXt',
          totalSize: 900 * 1024,
        );
        await expectLater(
          service.compress(source, ImageCompressionPolicies.product),
          throwsA(
            predicate(
              (Object? e) => _isFailure(e, ImageCompressionFailure.corrupt),
            ),
          ),
        );
      },
    );

    test(
      'HEIC input with no working decoder is unsupported, not corrupt',
      () async {
        // Android truth: plugin decodes via BitmapFactory (no HEIF), Dart
        // fallback has no HEIC decoder either. A valid HEIC file must
        // surface unsupportedFormat so callers map it correctly.
        final fake = FakeEncoder(
          failFormats: {
            ImageFormatKind.webp,
            ImageFormatKind.png,
            ImageFormatKind.jpeg,
          },
        );
        final service = ImageCompressionService(encoder: fake.call);
        final source = heicFixture(
          width: 1600,
          height: 1200,
          totalSize: 900 * 1024,
        );
        await expectLater(
          service.compress(source, ImageCompressionPolicies.product),
          throwsA(
            predicate(
              (Object? e) =>
                  _isFailure(e, ImageCompressionFailure.unsupportedFormat),
            ),
          ),
        );
      },
    );

    test('ICC-only compliant PNG skips (color profile preserved)', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      final source = pngFixture(
        width: 480,
        height: 480,
        withIccp: true,
        totalSize: 60 * 1024,
      );
      final result = await service.compress(
        source,
        ImageCompressionPolicies.avatar,
      );
      expect(result.skipped, isTrue);
      expect(fake.calls, isEmpty);
    });

    test('tEXt PNG is re-encoded, not skipped (sensitive metadata)', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      final source = pngFixture(
        width: 480,
        height: 480,
        extraChunkType: 'tEXt',
        totalSize: 60 * 1024,
      );
      final result = await service.compress(
        source,
        ImageCompressionPolicies.avatar,
      );
      expect(result.skipped, isFalse);
      expect(fake.calls, isNotEmpty);
    });

    test('mirrored EXIF routes to the fallback encoder first', () async {
      final primary = FakeEncoder();
      final fallback = FakeEncoder();
      final service = ImageCompressionService(
        encoder: primary.call,
        fallbackEncoder: fallback.call,
        preferFallbackWhenMirrored: true,
      );
      await service.compress(
        jpegFixture(
          width: 800,
          height: 600,
          orientation: 2,
          totalSize: 500 * 1024,
        ),
        ImageCompressionPolicies.product,
      );
      expect(fallback.calls, isNotEmpty);
      expect(primary.calls, isEmpty);

      // Pure rotation (6) stays on the native path.
      primary.calls.clear();
      fallback.calls.clear();
      await service.compress(
        jpegFixture(
          width: 800,
          height: 600,
          orientation: 6,
          totalSize: 500 * 1024,
        ),
        ImageCompressionPolicies.product,
      );
      expect(primary.calls, isNotEmpty);
      expect(fallback.calls, isEmpty);
    });

    test('cancellation stops the ladder between attempts', () async {
      final fake = FakeEncoder(sizeFor: (_, _, _, _) => 900 * 1024);
      final service = ImageCompressionService(encoder: fake.call);
      var cancelled = false;
      final source = jpegFixture(
        width: 4000,
        height: 3000,
        totalSize: 2000 * 1024,
      );
      await expectLater(
        service.compress(
          source,
          ImageCompressionPolicies.product,
          isCancelled: () {
            if (fake.calls.isNotEmpty) cancelled = true;
            return cancelled;
          },
        ),
        throwsA(
          predicate(
            (Object? e) => _isFailure(e, ImageCompressionFailure.cancelled),
          ),
        ),
      );
      expect(fake.calls.length, 1);
    });
  });

  group('guards', () {
    test('source over the byte budget is refused before inspection', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      final policy = ImageCompressionPolicies.product.copyWith(
        maxSourceBytes: 1024,
      );
      await expectLater(
        service.compress(Uint8List(2048), policy),
        throwsA(
          predicate(
            (Object? e) => _isFailure(e, ImageCompressionFailure.tooLarge),
          ),
        ),
      );
      expect(fake.calls, isEmpty);
    });

    test('pixel-bomb dimensions are refused before encoding', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      final source = pngFixture(width: 20000, height: 20000); // 400MP declared
      await expectLater(
        service.compress(source, ImageCompressionPolicies.product),
        throwsA(
          predicate(
            (Object? e) => _isFailure(e, ImageCompressionFailure.tooLarge),
          ),
        ),
      );
      expect(fake.calls, isEmpty);
    });

    test('empty input is refused', () async {
      final service = ImageCompressionService(encoder: FakeEncoder().call);
      await expectLater(
        service.compress(Uint8List(0), ImageCompressionPolicies.avatar),
        throwsA(
          predicate(
            (Object? e) => _isFailure(e, ImageCompressionFailure.empty),
          ),
        ),
      );
    });
  });

  group('policy presets (parity with the admin app mirror)', () {
    test('every preset matches the agreed table', () {
      void check(ImageCompressionPolicy p, int edge, int q, int targetKB) {
        expect(p.maxLongEdge, edge, reason: p.name);
        expect(p.quality, q, reason: p.name);
        expect(p.targetBytes, targetKB * 1024, reason: p.name);
      }

      check(ImageCompressionPolicies.avatar, 512, 85, 150);
      check(ImageCompressionPolicies.review, 1280, 80, 350);
      check(ImageCompressionPolicies.complaint, 1600, 85, 500);
      check(ImageCompressionPolicies.supportAttachment, 1280, 80, 350);
      check(ImageCompressionPolicies.product, 1600, 85, 400);
      check(ImageCompressionPolicies.category, 1024, 85, 250);
      check(ImageCompressionPolicies.marketingBanner, 1920, 88, 600);
      check(ImageCompressionPolicies.receipt, 2400, 92, 1500);
      expect(ImageCompressionPolicies.receipt.minQuality, 75);
      for (final p in [
        ImageCompressionPolicies.avatar,
        ImageCompressionPolicies.product,
        ImageCompressionPolicies.receipt,
      ]) {
        expect(p.hardMaxBytes, 5 * 1024 * 1024, reason: p.name);
      }
    });
  });

  group('complaint photo server limit', () {
    test(
      'clamped policy lands under the 400k base64-char server check',
      () async {
        // Server: length(photo) <= 400000 (base64 chars) ⇒ <=300000 bytes.
        // The panel clamps targetBytes to 300000 and rejects above it; here
        // the ladder must pull a 900KB source under the clamp.
        final fake = FakeEncoder(
          sizeFor: (w, h, q, f) => switch (q) {
            >= 85 => 500 * 1024,
            >= 73 => 350 * 1024,
            _ => 250 * 1024,
          },
        );
        final service = ImageCompressionService(encoder: fake.call);
        final policy = ImageCompressionPolicies.complaint.copyWith(
          targetBytes: 300000,
        );
        final source = jpegFixture(
          width: 3000,
          height: 2000,
          totalSize: 900 * 1024,
        );
        final result = await service.compress(source, policy);
        expect(result.bytes.length, lessThanOrEqualTo(300000));
        expect(base64Encode(result.bytes).length, lessThanOrEqualTo(400000));
      },
    );

    test('WebP success reports webp MIME, extension and filename', () async {
      final fake = FakeEncoder();
      final service = ImageCompressionService(encoder: fake.call);
      final result = await service.compress(
        jpegFixture(width: 2000, height: 1500, totalSize: 800 * 1024),
        ImageCompressionPolicies.product,
      );
      expect(result.format, ImageFormatKind.webp);
      expect(result.mimeType, 'image/webp');
      expect(result.extension, 'webp');
      expect(result.fileNameFor('photo.jpg'), 'photo.webp');
    });
  });

  group('batch', () {
    test('compressAll bounds concurrency and preserves order', () async {
      final fake = FakeEncoder(delay: const Duration(milliseconds: 60));
      final service = ImageCompressionService(encoder: fake.call);
      final sources = [
        for (var i = 0; i < 5; i++)
          jpegFixture(
            width: 2000 + i * 100,
            height: 1500,
            totalSize: 700 * 1024,
          ),
      ];
      final results = await service.compressAll(
        sources,
        ImageCompressionPolicies.product,
        concurrency: 2,
      );
      expect(results.length, 5);
      expect(fake.maxConcurrent, lessThanOrEqualTo(2));
      for (var i = 0; i < 5; i++) {
        expect(results[i].width, 1600);
        expect(results[i].originalWidth, 2000 + i * 100);
      }
    });
  });
}
