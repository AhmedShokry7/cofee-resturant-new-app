/// Immutable compression policy for one kind of uploaded image.
///
/// A policy is a starting target, not a universal hard limit: the service
/// tries the requested quality first and only steps down within the bounded
/// ladder the policy allows. See `ImageCompressionService`.
///
/// Policies mirror the server-side bucket limits that already exist
/// (5 MiB, JPEG/PNG/WebP) in `supabase/migrations/084_customer_profile_avatars.sql`
/// and `124_product_images_storage.sql`.
library;

import 'dart:typed_data';

import 'package:new_coffee/core/image_compression/image_inspector.dart';

/// The real container format of a set of bytes, as sniffed from signatures.
///
/// Never trust a file name for this: pickers keep the original name while
/// re-encoding the bytes.
enum ImageFormatKind {
  jpeg('jpg', 'image/jpeg'),
  png('png', 'image/png'),
  webp('webp', 'image/webp'),
  heic('heic', 'image/heic'),
  gif('gif', 'image/gif'),
  bmp('bmp', 'image/bmp'),
  svg('svg', 'image/svg+xml'),
  pdf('pdf', 'application/pdf'),
  unknown('', 'application/octet-stream');

  const ImageFormatKind(this.extension, this.mimeType);

  final String extension;
  final String mimeType;

  /// Whether this format can carry an alpha channel at all.
  bool get supportsAlpha =>
      this == png || this == webp || this == gif || this == heic;

  /// Whether the storage buckets of this project accept this format.
  bool get isBucketApproved => this == jpeg || this == png || this == webp;
}

/// How one purpose's images are processed before upload.
class ImageCompressionPolicy {
  const ImageCompressionPolicy({
    required this.maxLongEdge,
    required this.quality,
    required this.targetBytes,
    this.name = '',
    this.hardMaxBytes = 5 * 1024 * 1024,
    this.maxSourceBytes = 32 * 1024 * 1024,
    this.maxPixels = 40 * 1024 * 1024,
    this.minQuality = 45,
    this.maxAttempts = 4,
    this.preferWebP = true,
    this.stripMetadata = true,
    this.allowTargetExceededResult = true,
    this.passThroughUnparseableWithinLimits = true,
    this.flattenAlphaToJpeg = false,
  });

  /// Human-readable purpose name, for logs and tests. Never localised UI.
  final String name;

  /// Longest permitted output edge in pixels, after EXIF orientation.
  /// The output is never upscaled beyond the source.
  final int maxLongEdge;

  /// First quality tried (1-100).
  final int quality;

  /// Soft size goal in encoded bytes. The ladder stops as soon as an
  /// attempt lands at or under it.
  final int targetBytes;

  /// Hard ceiling: a result above this is never handed to an uploader.
  /// Defaults to the buckets' 5 MiB server-side limit.
  final int hardMaxBytes;

  /// Sources larger than this are refused before any decoding.
  final int maxSourceBytes;

  /// Decoded pixel budget; guards against pixel bombs.
  final int maxPixels;

  /// Ladder floor. Quality never drops below this, so readability (receipts
  /// above all) is not traded away for an arbitrary byte count.
  final int minQuality;

  /// Bounded number of encode attempts, always from the original bytes.
  final int maxAttempts;

  /// Prefer WebP for opaque photographs; JPEG is the fallback.
  final bool preferWebP;

  /// Re-encode (which strips EXIF/GPS) even when the original already fits,
  /// if it still carries metadata segments.
  final bool stripMetadata;

  /// When every attempt is still above [targetBytes], return the smallest
  /// attempt instead of failing. Receipts set this: a readable over-target
  /// document beats a rejected one.
  final bool allowTargetExceededResult;

  /// Legacy-compatibility pass-through: bytes whose headers cannot be
  /// parsed (tiny synthetic fixtures in existing tests, truncated headers)
  /// are returned untouched when they are already within every size limit.
  /// Large unparseable inputs are still rejected. Set false for strict
  /// validation.
  final bool passThroughUnparseableWithinLimits;

  /// Deliberately flatten alpha onto JPEG. Default false: transparent
  /// images are never flattened (the background would change meaning).
  /// The one existing exception is the FCM campaign image, whose alpha
  /// channel is meaningless in a push notification and whose size
  /// ceiling lossless PNG cannot meet — that call site opts in
  /// explicitly and documents why.
  final bool flattenAlphaToJpeg;

  ImageCompressionPolicy copyWith({
    int? maxLongEdge,
    int? quality,
    int? targetBytes,
    int? hardMaxBytes,
    int? maxSourceBytes,
    int? maxPixels,
    int? minQuality,
    int? maxAttempts,
    bool? preferWebP,
    bool? stripMetadata,
    bool? allowTargetExceededResult,
    bool? passThroughUnparseableWithinLimits,
    bool? flattenAlphaToJpeg,
  }) {
    return ImageCompressionPolicy(
      name: name,
      maxLongEdge: maxLongEdge ?? this.maxLongEdge,
      quality: quality ?? this.quality,
      targetBytes: targetBytes ?? this.targetBytes,
      hardMaxBytes: hardMaxBytes ?? this.hardMaxBytes,
      maxSourceBytes: maxSourceBytes ?? this.maxSourceBytes,
      maxPixels: maxPixels ?? this.maxPixels,
      minQuality: minQuality ?? this.minQuality,
      maxAttempts: maxAttempts ?? this.maxAttempts,
      preferWebP: preferWebP ?? this.preferWebP,
      stripMetadata: stripMetadata ?? this.stripMetadata,
      allowTargetExceededResult:
          allowTargetExceededResult ?? this.allowTargetExceededResult,
      passThroughUnparseableWithinLimits:
          passThroughUnparseableWithinLimits ??
          this.passThroughUnparseableWithinLimits,
      flattenAlphaToJpeg: flattenAlphaToJpeg ?? this.flattenAlphaToJpeg,
    );
  }
}

/// The starting policies for every image purpose in the project.
///
/// Values are the agreed starting targets from the performance plan; they
/// are deliberately overridable per call site via
/// [ImageCompressionPolicy.copyWith] (the order-issue photo, for example,
/// is clamped to the database column limit — see its call site).
///
/// The customer and admin apps are separate packages with no shared
/// code, so this file is mirrored in the admin app
/// (`app/admin_app/lib/core/image_compression/`). The preset values are
/// pinned by identical parity tests in both apps' test suites; the
/// extraction into a shared local package was considered and deferred
/// (see docs/performance-optimization/IMAGE_COMPRESSION.md §10) because
/// it would touch both apps' dependency graphs during concurrent
/// workstreams for no behavioural gain.
abstract final class ImageCompressionPolicies {
  /// Profile avatar: 512 px, q85, 150 KB.
  static const avatar = ImageCompressionPolicy(
    name: 'avatar',
    maxLongEdge: 512,
    quality: 85,
    targetBytes: 150 * 1024,
  );

  /// Customer review photo: 1280 px, q80, 350 KB.
  /// No review-photo flow exists yet; kept ready for one.
  static const review = ImageCompressionPolicy(
    name: 'review',
    maxLongEdge: 1280,
    quality: 80,
    targetBytes: 350 * 1024,
  );

  /// Customer complaint / order-issue photo: 1600 px, q85, 500 KB.
  /// Callers whose storage is narrower (the order-issue `photo` column)
  /// clamp `targetBytes` with `copyWith`.
  static const complaint = ImageCompressionPolicy(
    name: 'complaint',
    maxLongEdge: 1600,
    quality: 85,
    targetBytes: 500 * 1024,
  );

  /// Support attachment: 1280 px, q80, 350 KB.
  /// No support-attachment flow exists yet; kept ready for one.
  static const supportAttachment = ImageCompressionPolicy(
    name: 'supportAttachment',
    maxLongEdge: 1280,
    quality: 80,
    targetBytes: 350 * 1024,
  );

  /// Product image: 1600 px, q85, 400 KB.
  static const product = ImageCompressionPolicy(
    name: 'product',
    maxLongEdge: 1600,
    quality: 85,
    targetBytes: 400 * 1024,
  );

  /// Category image: 1024 px, q85, 250 KB.
  static const category = ImageCompressionPolicy(
    name: 'category',
    maxLongEdge: 1024,
    quality: 85,
    targetBytes: 250 * 1024,
  );

  /// Marketing banner: 1920 px, q88, 600 KB.
  static const marketingBanner = ImageCompressionPolicy(
    name: 'marketingBanner',
    maxLongEdge: 1920,
    quality: 88,
    targetBytes: 600 * 1024,
  );

  /// Staff/customer avatar in the admin app shares the avatar policy.
  static const staffAvatar = avatar;

  /// Receipt or document: 2400 px, q92, 1.5 MB.
  ///
  /// Readability wins: the ladder floor is 75 and an over-target result is
  /// returned rather than degraded further. No receipt-upload flow exists
  /// yet; kept ready for one.
  static const receipt = ImageCompressionPolicy(
    name: 'receipt',
    maxLongEdge: 2400,
    quality: 92,
    targetBytes: 1500 * 1024,
    minQuality: 75,
  );
}

/// The format a set of bytes really is, from its signature.
///
/// Falls back to [ImageFormatKind.unknown] for anything unrecognised
/// (including empty input).
ImageFormatKind sniffImageFormat(Uint8List bytes) => inspectImage(bytes).format;
