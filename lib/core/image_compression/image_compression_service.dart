/// Centralized, adaptive image compression before upload.
///
/// Every applicable upload in both apps passes through this pipeline:
/// inspect headers → validate → (skip when already compliant) → bounded
/// re-encode ladder from the original bytes → verify output → hand the
/// caller verified bytes with the real format/MIME/dimensions.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:new_coffee/core/image_compression/image_compression_policy.dart';
import 'package:new_coffee/core/image_compression/image_inspector.dart';

/// Why compression refused.
enum ImageCompressionFailure {
  /// Input is empty.
  empty,

  /// Input exceeds the source byte or pixel budget.
  tooLarge,

  /// Input signature is not a supported raster image.
  unsupportedFormat,

  /// Input claims an image format but cannot be decoded by any available
  /// encoder, or its headers are unparseable and it does not qualify for
  /// the legacy within-limits pass-through.
  corrupt,

  /// No attempt produced output within the policy hard ceiling.
  overHardLimit,

  /// Caller cancelled between attempts.
  cancelled,
}

/// Failure carrying a machine-readable [failure] for UI mapping.
/// Messages never contain image bytes or metadata.
class ImageCompressionException implements Exception {
  const ImageCompressionException(this.failure, [this.detail]);

  final ImageCompressionFailure failure;
  final String? detail;

  @override
  String toString() =>
      'ImageCompressionException($failure${detail == null ? '' : ': $detail'})';
}

/// Encodes [source] once: resize to exactly [targetWidth]×[targetHeight]
/// (already computed by the service — never upscale, aspect preserved),
/// at [quality], into [format], applying [rotateDegrees] clockwise.
/// Throws when the platform cannot do this encode.
typedef ImageEncoder = Future<Uint8List> Function(
  Uint8List source, {
  required int targetWidth,
  required int targetHeight,
  required int quality,
  required ImageFormatKind format,
  required int rotateDegrees,
});

/// The verified outcome of one compression run.
class ImageCompressionResult {
  const ImageCompressionResult({
    required this.bytes,
    required this.format,
    this.width,
    this.height,
    required this.originalByteCount,
    this.originalFormat = ImageFormatKind.unknown,
    this.originalWidth,
    this.originalHeight,
    this.qualityUsed,
    this.attempts = 0,
    this.skipped = false,
    this.targetExceeded = false,
    this.duration = Duration.zero,
  });

  /// Bytes safe to upload: verified format, extension and MIME agree.
  final Uint8List bytes;

  /// Real format of [bytes], sniffed from its signature.
  final ImageFormatKind format;

  /// Verified output dimensions when the container declares them.
  final int? width;
  final int? height;

  final int originalByteCount;
  final ImageFormatKind originalFormat;
  final int? originalWidth;
  final int? originalHeight;

  /// Quality of the accepted attempt; null when the original passed through.
  final int? qualityUsed;

  /// Encode attempts actually made (0 when skipped).
  final int attempts;

  /// True when the original already satisfied the policy (or is an
  /// excluded type such as an animated GIF) and was returned untouched.
  final bool skipped;

  /// True when the accepted result is above the policy soft target but
  /// within the hard ceiling (readability policies rely on this).
  final bool targetExceeded;

  final Duration duration;

  String get mimeType => format.mimeType;
  String get extension => format.extension;

  /// Absolute saving ratio in [0, 1); 0 when skipped or larger.
  double get savingsRatio {
    if (originalByteCount <= 0 || skipped) return 0;
    final saved = originalByteCount - bytes.length;
    return saved <= 0 ? 0 : saved / originalByteCount;
  }

  /// File name for [bytes] keeping the stem of [originalName].
  String fileNameFor(String originalName) =>
      imageFileNameWithFormat(originalName, format);

  /// Admin-facing one-liner, e.g. "2.4 MB → 380 KB (−84%)".
  String get summary {
    final from = formatImageBytes(originalByteCount);
    if (skipped) return from;
    final pct = (savingsRatio * 100).round();
    return '$from → ${formatImageBytes(bytes.length)} (−$pct%)';
  }
}

/// One ladder step: encode the *original* at this quality and scale.
typedef _Attempt = ({int quality, double scale});

/// The centralized compression pipeline.
class ImageCompressionService {
  const ImageCompressionService({
    required this.encoder,
    this.fallbackEncoder,
    this.preferFallbackWhenMirrored = false,
  });

  /// Primary encoder (native `flutter_image_compress` by default).
  final ImageEncoder encoder;

  /// Optional second encoder tried with identical arguments when the
  /// primary throws or returns nothing (the pure-Dart `image` path,
  /// which also covers platforms the native plugin does not support).
  final ImageEncoder? fallbackEncoder;

  /// When true and the source has a mirrored EXIF orientation
  /// (2/4/5/7), the fallback encoder runs *first*.
  ///
  /// Android's native handler reads only `rotationDegrees` and cannot
  /// flip mirrored images (verified against plugin source and on an
  /// emulator); the Dart fallback's `bakeOrientation` flips correctly
  /// for all eight orientations. Production wiring enables this only
  /// on Android: on Web the browser's canvas decode applies the full
  /// orientation including flips (and the Dart fallback would run on
  /// the main thread there — Flutter's web `compute` does not use a
  /// Web Worker), and iOS's ImageIO pipeline is expected to apply it
  /// (pending physical-device verification).
  final bool preferFallbackWhenMirrored;

  /// Processes [source] under [policy].
  ///
  /// [isCancelled], when it returns true, aborts between attempts (a
  /// running native encode cannot be interrupted) with
  /// [ImageCompressionFailure.cancelled].
  ///
  /// Format-based exclusions pass through untouched when within the hard
  /// ceiling: animated GIFs, SVG, PDF. QR/barcode/exact-pixel images need
  /// a dedicated policy decision by their (future) call site — none exist
  /// in the apps today.
  Future<ImageCompressionResult> compress(
    Uint8List source,
    ImageCompressionPolicy policy, {
    bool Function()? isCancelled,
  }) async {
    final stopwatch = Stopwatch()..start();
    if (source.isEmpty) {
      throw const ImageCompressionException(ImageCompressionFailure.empty);
    }
    if (source.length > policy.maxSourceBytes) {
      throw const ImageCompressionException(
        ImageCompressionFailure.tooLarge,
        'source bytes over budget',
      );
    }

    final inspection = inspectImage(source);
    final pixels = inspection.pixels;
    if (pixels != null && pixels > policy.maxPixels) {
      throw const ImageCompressionException(
        ImageCompressionFailure.tooLarge,
        'source pixels over budget',
      );
    }

    // Types that must never be blindly re-encoded.
    if (inspection.format == ImageFormatKind.gif ||
        inspection.format == ImageFormatKind.svg ||
        inspection.format == ImageFormatKind.pdf) {
      if (source.length > policy.hardMaxBytes) {
        throw const ImageCompressionException(
          ImageCompressionFailure.tooLarge,
          'excluded format over hard ceiling',
        );
      }
      return _passThrough(source, inspection, policy, stopwatch);
    }

    final unparseable =
        inspection.format == ImageFormatKind.unknown ||
        inspection.displayWidth == null ||
        inspection.displayHeight == null;

    if (unparseable) {
      // Headers could not be read: nothing safe to resize from. Within
      // every limit, legacy callers keep their previous behaviour and the
      // original goes through untouched; anything larger is refused
      // instead of being decoded blind.
      if (policy.passThroughUnparseableWithinLimits &&
          source.length <= policy.targetBytes &&
          source.length <= policy.hardMaxBytes) {
        return _passThrough(source, inspection, policy, stopwatch);
      }
      if (inspection.format == ImageFormatKind.unknown &&
          source.length > policy.hardMaxBytes) {
        throw const ImageCompressionException(
          ImageCompressionFailure.tooLarge,
          'unparseable input over hard ceiling',
        );
      }
      // Known format but unreadable dimensions and over target: fall
      // through to the ladder with the policy edge as both bounds. The
      // encoder may still decode it; verification decides acceptance.
    } else if (_alreadySatisfies(source, inspection, policy)) {
      return _passThrough(source, inspection, policy, stopwatch);
    }

    if (inspection.format == ImageFormatKind.unknown &&
        !policy.passThroughUnparseableWithinLimits) {
      throw const ImageCompressionException(
        ImageCompressionFailure.unsupportedFormat,
      );
    }

    final ladder = _ladder(policy);
    ImageCompressionResult? best;
    var attempts = 0;
    Object? lastError;

    for (final attempt in ladder) {
      if (isCancelled?.call() ?? false) {
        throw const ImageCompressionException(
          ImageCompressionFailure.cancelled,
        );
      }
      attempts++;
      final (targetW, targetH) = _targetDimensions(
        inspection,
        policy,
        attempt.scale,
      );
      final formats = _formatChain(inspection, policy);
      for (final format in formats) {
        if (isCancelled?.call() ?? false) {
          throw const ImageCompressionException(
            ImageCompressionFailure.cancelled,
          );
        }
        // Encoder order: normally native first, Dart fallback only
        // when native cannot encode. For mirrored EXIF on platforms
        // whose native handler cannot flip (Android), the fallback
        // goes first — see preferFallbackWhenMirrored.
        final mirroredFirst =
            preferFallbackWhenMirrored &&
            fallbackEncoder != null &&
            inspection.hasMirroredOrientation;
        final orderedEncoders = mirroredFirst
            ? [fallbackEncoder!, encoder]
            : [encoder, ?fallbackEncoder];
        Uint8List? encoded;
        for (final encode in orderedEncoders) {
          try {
            encoded = await encode(
              source, // every attempt starts from the original bytes
              targetWidth: targetW,
              targetHeight: targetH,
              quality: attempt.quality,
              format: format,
              rotateDegrees: inspection.correctiveRotationDegrees,
            );
          } catch (error) {
            lastError = error;
            encoded = null;
          }
          if (encoded != null && encoded.isNotEmpty) break;
        }
        if (encoded == null || encoded.isEmpty) continue;

        final verified = _verify(
          encoded,
          inspection,
          policy,
          originalByteCount: source.length,
          targetW: targetW,
          targetH: targetH,
          quality: attempt.quality,
          attempts: attempts,
          stopwatch: stopwatch,
        );
        if (verified == null) continue;
        if (best == null || verified.bytes.length < best.bytes.length) {
          best = verified;
        }
        if (verified.bytes.length <= policy.targetBytes) {
          return verified;
        }
        break; // this attempt produced a usable encode; step the ladder down
      }
    }

    final originalSatisfies = _originalAcceptable(source, inspection, policy);
    if (best != null) {
      if (best.bytes.length > policy.hardMaxBytes) {
        throw const ImageCompressionException(
          ImageCompressionFailure.overHardLimit,
        );
      }
      // Larger than a compliant original? Keep the original. Larger than
      // a non-compliant one (e.g. it carried GPS metadata)? The stripped
      // encode still wins — privacy over bytes.
      if (best.bytes.length >= source.length && originalSatisfies) {
        return _passThrough(source, inspection, policy, stopwatch);
      }
      if (best.bytes.length > policy.targetBytes &&
          !policy.allowTargetExceededResult) {
        throw const ImageCompressionException(
          ImageCompressionFailure.overHardLimit,
          'result over target and policy forbids over-target results',
        );
      }
      return ImageCompressionResult(
        bytes: best.bytes,
        format: best.format,
        width: best.width,
        height: best.height,
        originalByteCount: source.length,
        originalFormat: inspection.format,
        originalWidth: inspection.displayWidth,
        originalHeight: inspection.displayHeight,
        qualityUsed: best.qualityUsed,
        attempts: attempts,
        targetExceeded: best.bytes.length > policy.targetBytes,
        duration: stopwatch.elapsed,
      );
    }

    if (originalSatisfies) {
      return _passThrough(source, inspection, policy, stopwatch);
    }
    if (inspection.format == ImageFormatKind.unknown) {
      throw const ImageCompressionException(
        ImageCompressionFailure.unsupportedFormat,
      );
    }
    if (inspection.format == ImageFormatKind.heic) {
      // Verified on Android: the plugin decodes via BitmapFactory,
      // which cannot decode HEIF/HEIC at any API level (ImageDecoder
      // can, but the plugin does not use it for byte input). iOS
      // decodes through ImageIO and succeeds before reaching here.
      // Report unsupported rather than corrupt: the file is fine, the
      // platform codec is not.
      throw const ImageCompressionException(
        ImageCompressionFailure.unsupportedFormat,
        'HEIC decode unsupported on this platform',
      );
    }
    throw ImageCompressionException(
      ImageCompressionFailure.corrupt,
      lastError?.toString(),
    );
  }

  /// Processes many images with bounded concurrency, preserving order.
  /// At most [concurrency] encodes run at once, so several full-resolution
  /// images are never held decoded simultaneously.
  Future<List<ImageCompressionResult>> compressAll(
    List<Uint8List> sources,
    ImageCompressionPolicy policy, {
    int concurrency = 2,
    bool Function()? isCancelled,
  }) async {
    final results = List<ImageCompressionResult?>.filled(sources.length, null);
    var next = 0;
    Future<void> worker() async {
      while (true) {
        final index = next++;
        if (index >= sources.length) return;
        results[index] = await compress(
          sources[index],
          policy,
          isCancelled: isCancelled,
        );
      }
    }

    final workers = math.min(concurrency < 1 ? 1 : concurrency, sources.length);
    await Future.wait([for (var i = 0; i < workers; i++) worker()]);
    return results.cast<ImageCompressionResult>();
  }

  bool _alreadySatisfies(
    Uint8List source,
    ImageInspection inspection,
    ImageCompressionPolicy policy,
  ) {
    if (!inspection.format.isBucketApproved) return false;
    if (source.length > policy.targetBytes) return false;
    final w = inspection.displayWidth;
    final h = inspection.displayHeight;
    if (w != null && h != null && math.max(w, h) > policy.maxLongEdge) {
      return false;
    }
    // EXIF orientation still needs correcting and sensitive metadata
    // (GPS/XMP/IPTC included) still needs stripping: both require one
    // re-encode. A lone color profile does not — skipping preserves it.
    if (inspection.exifOrientation != null && inspection.exifOrientation != 1) {
      return false;
    }
    if (policy.stripMetadata && inspection.hasSensitiveMetadata) return false;
    return true;
  }

  /// Whether the untouched original may be uploaded as-is: approved
  /// format, within the hard ceiling, dimensions within policy (or
  /// unknown), and no forbidden alpha→JPEG flattening.
  bool _originalAcceptable(
    Uint8List source,
    ImageInspection inspection,
    ImageCompressionPolicy policy,
  ) {
    if (source.length > policy.hardMaxBytes) return false;
    if (!inspection.format.isBucketApproved) return false;
    final w = inspection.displayWidth;
    final h = inspection.displayHeight;
    if (w != null && h != null && math.max(w, h) > policy.maxLongEdge) {
      return false;
    }
    if (policy.stripMetadata && inspection.hasSensitiveMetadata) return false;
    if (inspection.exifOrientation != null && inspection.exifOrientation != 1) {
      return false;
    }
    return true;
  }

  /// The bounded ladder: requested quality first, then quality steps,
  /// then dimension scales — never below [ImageCompressionPolicy.minQuality],
  /// never more than [ImageCompressionPolicy.maxAttempts] steps.
  List<_Attempt> _ladder(ImageCompressionPolicy policy) {
    final q = policy.quality.clamp(1, 100);
    final floor = policy.minQuality.clamp(1, q);
    int stepDown(int by) => math.max(floor, q - by);
    final raw = <_Attempt>[
      (quality: q, scale: 1.0),
      (quality: stepDown(12), scale: 1.0),
      (quality: stepDown(25), scale: 0.85),
      (quality: floor, scale: 0.7),
    ];
    final seen = <(int, double)>{};
    return [
      for (final a in raw)
        if (seen.add((a.quality, a.scale))) a,
    ].take(policy.maxAttempts < 1 ? 1 : policy.maxAttempts).toList();
  }

  /// Explicit intended output dimensions. Passing these exact values as
  /// both bounds is what makes every platform (notably Web, whose
  /// min/greater-of-two-bounds semantics differ) land on them.
  (int, int) _targetDimensions(
    ImageInspection inspection,
    ImageCompressionPolicy policy,
    double scale,
  ) {
    final w = inspection.displayWidth;
    final h = inspection.displayHeight;
    if (w == null || h == null || w <= 0 || h <= 0) {
      final edge = (policy.maxLongEdge * scale).round().clamp(1, 1 << 30);
      return (edge, edge);
    }
    final factor = math.min(1.0, policy.maxLongEdge / math.max(w, h)) * scale;
    // Never upscale, never collapse a side to zero.
    final tw = math.max(1, (w * factor).floor());
    final th = math.max(1, (h * factor).floor());
    return (tw, th);
  }

  List<ImageFormatKind> _formatChain(
    ImageInspection inspection,
    ImageCompressionPolicy policy,
  ) {
    if (inspection.hasAlpha && !policy.flattenAlphaToJpeg) {
      // Alpha must survive: WebP first, PNG as the certain fallback.
      // JPEG would flatten transparency onto black — never offered
      // unless the caller explicitly opted into flattening.
      return [if (policy.preferWebP) ImageFormatKind.webp, ImageFormatKind.png];
    }
    return [if (policy.preferWebP) ImageFormatKind.webp, ImageFormatKind.jpeg];
  }

  /// Verifies one encode: real signature in an approved format, alpha
  /// preserved when the source had it, dimensions within the intended
  /// bounds (1 px tolerance for encoder rounding).
  ImageCompressionResult? _verify(
    Uint8List encoded,
    ImageInspection sourceInspection,
    ImageCompressionPolicy policy, {
    required int originalByteCount,
    required int targetW,
    required int targetH,
    required int quality,
    required int attempts,
    required Stopwatch stopwatch,
  }) {
    final out = inspectImage(encoded);
    if (!out.format.isBucketApproved) return null;
    if (sourceInspection.hasAlpha &&
        !policy.flattenAlphaToJpeg &&
        out.format == ImageFormatKind.jpeg) {
      return null;
    }
    final w = out.width;
    final h = out.height;
    if (w != null && h != null) {
      // Encoders that applied EXIF rotation swap the axes relative to the
      // stored source; the intended bounds already use display axes, so
      // accept either orientation within tolerance.
      final fitsDirect = w <= targetW + 1 && h <= targetH + 1;
      final fitsSwapped = w <= targetH + 1 && h <= targetW + 1;
      if (!fitsDirect && !fitsSwapped) return null;
      if (math.max(w, h) > policy.maxLongEdge + 1) return null;
    }
    return ImageCompressionResult(
      bytes: encoded,
      format: out.format,
      width: w,
      height: h,
      originalByteCount: originalByteCount,
      originalFormat: sourceInspection.format,
      originalWidth: sourceInspection.displayWidth,
      originalHeight: sourceInspection.displayHeight,
      qualityUsed: quality,
      attempts: attempts,
      duration: stopwatch.elapsed,
    );
  }

  ImageCompressionResult _passThrough(
    Uint8List source,
    ImageInspection inspection,
    ImageCompressionPolicy policy,
    Stopwatch stopwatch,
  ) {
    return ImageCompressionResult(
      bytes: source,
      format: inspection.format,
      width: inspection.displayWidth,
      height: inspection.displayHeight,
      originalByteCount: source.length,
      originalFormat: inspection.format,
      originalWidth: inspection.displayWidth,
      originalHeight: inspection.displayHeight,
      skipped: true,
      duration: stopwatch.elapsed,
    );
  }
}
