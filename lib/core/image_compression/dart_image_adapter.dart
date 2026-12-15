/// Pure-Dart fallback encoder based on the `image` package.
///
/// Used when the native/web `flutter_image_compress` path cannot encode
/// (unsupported platform such as Windows/Linux desktop, or a container the
/// platform codec refuses, e.g. BMP). It honours the service's explicit
/// target dimensions and quality ladder; format mapping differs slightly
/// from the native path — WebP requests become JPEG (opaque) because the
/// Dart encoder available here writes no lossy WebP, while PNG (alpha) is
/// honoured. Output is still signature-verified by the service, so the
/// recorded format is always the real one.
///
/// Orientation is corrected with `bakeOrientation`, which handles all
/// eight EXIF orientations including mirrored ones; the service's
/// `rotateDegrees` (pure-rotation subset) is therefore not applied again.
///
/// Threading: decoding/resizing/encoding a multi-megapixel image in Dart
/// takes hundreds of milliseconds to seconds. The production entry point
/// ([dartImageCompressEncodeIsolate], wired as the apps' fallback
/// encoder) runs that work through `compute`: a background isolate on
/// native platforms, so the UI isolate never blocks there.
///
/// Web caveat (verified in the Flutter SDK source,
/// `foundation/_isolates_web.dart` + `isolates.dart` docs): on Web,
/// `compute` runs the callback on the *current event loop* — there is
/// no Web Worker. A fallback encode on Web therefore blocks the page's
/// main thread for its duration. That is acceptable only because the
/// native canvas path is primary on Web and the fallback is reached
/// rarely (undecodable containers); the service also avoids routing
/// mirrored-EXIF images to this fallback on Web (see
/// `preferFallbackWhenMirrored`). [dartImageCompressEncode] runs the
/// same synchronous core on the caller's isolate for tests/callers
/// that already own an isolate.
library;

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

import 'package:new_coffee/core/image_compression/image_compression_policy.dart';
import 'package:new_coffee/core/image_compression/image_inspector.dart';

/// Decoded-pixel budget for the Dart fallback (mirrors the admin app's
/// `dartImageMaxDecodePixels`): generous for phone originals, hostile
/// dimensions rejected before allocation.
const int dartImageMaxDecodePixels = 16 * 1024 * 1024;

/// The synchronous encode core. Throws [FormatException] on undecodable
/// input so the service can move to its next attempt/failure path.
Uint8List _encodeSync(
  Uint8List source, {
  required int targetWidth,
  required int targetHeight,
  required int quality,
  required ImageFormatKind format,
}) {
  final detected = inspectImage(source).format;
  final decoder = switch (detected) {
    ImageFormatKind.jpeg => img.JpegDecoder(
      maxPixels: dartImageMaxDecodePixels,
    ),
    ImageFormatKind.png => img.PngDecoder(maxPixels: dartImageMaxDecodePixels),
    ImageFormatKind.gif =>
      img.GifDecoder()..maxPixels = dartImageMaxDecodePixels,
    ImageFormatKind.webp =>
      img.WebPDecoder()..maxPixels = dartImageMaxDecodePixels,
    ImageFormatKind.bmp => img.BmpDecoder(maxPixels: dartImageMaxDecodePixels),
    _ => null,
  };
  if (decoder == null) {
    throw FormatException('unsupported input for Dart encoder: $detected');
  }
  final decoded = decoder.decode(source, frame: 0);
  if (decoded == null) {
    throw const FormatException('Dart decoder returned no frame');
  }
  final upright = img.bakeOrientation(decoded);
  final resized =
      (upright.width == targetWidth && upright.height == targetHeight)
      ? upright
      : img.copyResize(
          upright,
          width: targetWidth,
          height: targetHeight,
          interpolation: img.Interpolation.average,
        );
  // The encoders re-emit whatever EXIF the decoded image carries —
  // including GPS. Clearing it here is what makes the fallback path
  // honour the service's strip-metadata guarantee (verified by the
  // GPS regression test). Orientation was already baked above.
  resized.exif.clear();
  resized.exif.thumbnailData = null;
  if (format == ImageFormatKind.png) {
    // PNG ignores `quality` in every encoder here; the service ladder
    // still bounds attempts and verifies the resulting size honestly.
    return Uint8List.fromList(img.encodePng(resized, level: 6));
  }
  return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
}

/// Decodes [source] (first frame), bakes orientation, resizes to the
/// exact target, and encodes — on the caller's isolate. Prefer
/// [dartImageCompressEncodeIsolate] in production paths.
Future<Uint8List> dartImageCompressEncode(
  Uint8List source, {
  required int targetWidth,
  required int targetHeight,
  required int quality,
  required ImageFormatKind format,
  required int rotateDegrees,
}) async {
  return _encodeSync(
    source,
    targetWidth: targetWidth,
    targetHeight: targetHeight,
    quality: quality,
    format: format,
  );
}

/// One [compute] job: everything [_encodeJob] needs, all sendable across
/// isolate ports (bytes plus plain integers).
typedef _EncodeJob = ({
  Uint8List source,
  int targetWidth,
  int targetHeight,
  int quality,
  int formatIndex,
});

Uint8List _encodeJob(_EncodeJob job) => _encodeSync(
  job.source,
  targetWidth: job.targetWidth,
  targetHeight: job.targetHeight,
  quality: job.quality,
  format: ImageFormatKind.values[job.formatIndex],
);

/// [dartImageCompressEncode] offloaded via `compute`: a background
/// isolate on native platforms (including Windows/Linux desktop,
/// where this is the only encoder), so fallback encoding never blocks
/// the UI isolate there. On Web, `compute` stays on the current event
/// loop (see the library doc) — the native canvas path is primary
/// there and this fallback should stay rare.
Future<Uint8List> dartImageCompressEncodeIsolate(
  Uint8List source, {
  required int targetWidth,
  required int targetHeight,
  required int quality,
  required ImageFormatKind format,
  required int rotateDegrees,
}) {
  return compute(_encodeJob, (
    source: source,
    targetWidth: targetWidth,
    targetHeight: targetHeight,
    quality: quality,
    formatIndex: format.index,
  ));
}
