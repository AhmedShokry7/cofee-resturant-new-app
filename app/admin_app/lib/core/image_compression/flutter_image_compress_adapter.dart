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
/// `rotate: 0` + `autoCorrectionAngle: true` + display-axis bounds.
/// Mirrored EXIF orientations (2/4/5/7) are not flipped by the native
/// handlers (Android reads only rotationDegrees); the Dart fallback
/// flips them via bakeOrientation.
library;


import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

import 'package:admin_app/core/image_compression/dart_image_adapter.dart';
import 'package:admin_app/core/image_compression/image_compression_policy.dart';
import 'package:admin_app/core/image_compression/image_compression_service.dart';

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

/// The admin app's shared service (stateless, safe to reuse): native/web
/// compression first, the pure-Dart `image` encoder as fallback for
/// platforms and containers the native plugin cannot handle (desktop,
/// BMP). The fallback matters because the admin dashboard is primarily
/// a web build, where the plugin path is canvas-based, and because
/// desktop builds have no native implementation at all.
final ImageCompressionService defaultImageCompressionService =
    ImageCompressionService(
      encoder: flutterImageCompressEncode,
      // Offloaded via compute: the Dart codec is far too slow to run on
      // the UI isolate for multi-megapixel inputs (desktop especially).
      // (On Web, compute stays on the main thread — see
      // dart_image_adapter.dart — so this fallback is rare there.)
      fallbackEncoder: dartImageCompressEncodeIsolate,
      // Android's native handler cannot flip mirrored EXIF (2/4/5/7);
      // route those to the Dart fallback, which bakes all eight
      // orientations. Not on Web (canvas decode flips itself, and the
      // fallback would block the page) or iOS (ImageIO expected to
      // apply flips; pending physical verification).
      preferFallbackWhenMirrored:
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
    );
