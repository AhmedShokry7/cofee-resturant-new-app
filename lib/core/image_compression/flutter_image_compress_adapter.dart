/// The production [ImageEncoder]: `flutter_image_compress` byte pipeline.
///
/// `compressWithList` is used everywhere (Android, iOS, Web, macOS) rather
/// than the file APIs: every existing upload flow in both apps already
/// holds `Uint8List` bytes, so no temporary files are created and none
/// need cleaning up. `keepExif: false` strips metadata including GPS;
/// `autoCorrectionAngle: true` applies EXIF orientation. Platforms the
/// plugin does not implement (Windows/Linux desktop) throw, which the
/// service handles as an encoder failure.
///
/// Rotation contract (verified against the plugin's own handlers and,
/// on Android, on a real emulator): the caller must pass `rotate: 0` and
/// bounds in *display* axes. Android's handler adds the caller's rotate
/// to the EXIF rotation it detects itself (and swaps the bounds), so
/// passing the corrective rotation double-rotates the image by 180°;
/// iOS's byte handler ignores `autoCorrectionAngle` and rotates after
/// scaling an already orientation-adjusted image; Web ignores `rotate`
/// and decodes orientation-applied pixels. All three therefore want
/// `rotate: 0` + `autoCorrectionAngle: true` + display-axis bounds,
/// which is what this adapter sends regardless of the typedef's
/// `rotateDegrees` (kept for the Dart fallback's older contract).
library;


import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

import 'package:new_coffee/core/image_compression/dart_image_adapter.dart';
import 'package:new_coffee/core/image_compression/image_compression_policy.dart';
import 'package:new_coffee/core/image_compression/image_compression_service.dart';

/// Maps a verified policy format to the plugin format. HEIC is an input
/// the platform decodes; it is never an output here because both storage
/// buckets reject it.
CompressFormat compressFormatOf(ImageFormatKind format) => switch (format) {
  ImageFormatKind.png => CompressFormat.png,
  ImageFormatKind.webp => CompressFormat.webp,
  _ => CompressFormat.jpeg,
};

/// The native/web encoder used by the apps' default service.
Future<Uint8List> flutterImageCompressEncode(
  Uint8List source, {
  required int targetWidth,
  required int targetHeight,
  required int quality,
  required ImageFormatKind format,
  required int rotateDegrees,
}) {
  // Both bounds are the *intended* output dimensions computed by the
  // service. Do not replace them with the policy edge: on Web the plugin
  // scales by the smaller of the two ratios, so edge/edge bounds would
  // leave wide images unresized.
  return FlutterImageCompress.compressWithList(
    source,
    minWidth: targetWidth,
    minHeight: targetHeight,
    quality: quality,
    // Deliberately not rotateDegrees: see the rotation contract above.
    rotate: 0,
    autoCorrectionAngle: true,
    keepExif: false,
    format: compressFormatOf(format),
  );
}

/// The customer app's shared service (stateless, safe to reuse):
/// native/web compression first, the pure-Dart `image` encoder (via
/// isolate `compute`) as fallback. The fallback exists for two cases
/// the native plugin cannot handle correctly: mirrored EXIF
/// orientations on Android (plugin cannot flip) and containers the
/// platform codec refuses. Mirrored routing is Android-only: Web's
/// canvas decode applies flips itself (and Web `compute` would block
/// the main thread), and iOS is expected to apply them via ImageIO
/// (pending physical-device verification).
final ImageCompressionService defaultImageCompressionService =
    ImageCompressionService(
      encoder: flutterImageCompressEncode,
      fallbackEncoder: dartImageCompressEncodeIsolate,
      preferFallbackWhenMirrored:
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
    );
