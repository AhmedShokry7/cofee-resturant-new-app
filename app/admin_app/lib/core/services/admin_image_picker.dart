import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'package:admin_app/core/catalog/admin_product_exception.dart';
import 'package:admin_app/core/image_compression/flutter_image_compress_adapter.dart';
import 'package:admin_app/core/image_compression/image_compression_policy.dart';
import 'package:admin_app/core/image_compression/image_compression_service.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/core/services/admin_image_bytes.dart';

/// The longest edge a picked picture keeps under the default (product)
/// policy. Kept as a named constant for existing callers/tests; the
/// authoritative bounds now live in the compression policies.
const int adminImageMaxEdge = 2048;

/// Maximum encoded bytes read from a picked file before decoding or resizing.
///
/// The source may be larger than the 5 MiB bucket limit so it can be shrunk,
/// but an unexpectedly large source is rejected before loading it in memory.
const int adminImageMaxSourceBytes = 32 * 1024 * 1024;

/// Maximum bytes requested from the picked-file source in one read operation.
const int adminImageReadChunkBytes = 1024 * 1024;

/// The quality the picture is re-encoded at under the default policy.
const int adminImageQuality = 85;

/// Picks a picture from the device and processes it under [policy].
///
/// This is the single ingestion point for uploaded images in the admin
/// app: every dialog that accepts a device file (product gallery,
/// category, banner, branch, bundle, staff, subscription, dining table,
/// visual editor, notification campaign) funnels through here, so the
/// centralized compression pipeline runs exactly once, before any
/// repository sees the bytes. Picker resize hints only bound what the
/// browser/platform hands over early; the compression service's explicit
/// target dimensions are authoritative because hints are ignored or
/// misapplied on some platforms (notably: wide images on Web).
///
/// Returns null when the admin closes the picker.
Future<ProductImageSource?> pickAdminImage({
  ImageSource source = ImageSource.gallery,
  Future<XFile?> Function()? pickFile,
  ImageCompressionPolicy policy = ImageCompressionPolicies.product,
}) async {
  final picked =
      await (pickFile?.call() ??
          ImagePicker().pickImage(
            source: source,
            maxWidth: policy.maxLongEdge.toDouble(),
            maxHeight: policy.maxLongEdge.toDouble(),
            imageQuality: policy.quality,
          ));
  if (picked == null) return null;
  return adminImageSourceOf(picked, policy: policy);
}

/// The bytes of a picked file, processed under [policy], as a source.
///
/// The type comes from the bytes, not from the name: a picker may
/// re-encode a picture while keeping the original name. Sources that
/// already satisfy the policy pass through untouched; everything else is
/// resized/re-encoded by the centralized service (native WebP/JPEG/PNG
/// where supported, pure-Dart fallback elsewhere) and verified before it
/// can reach a repository. Failures keep the established admin messages:
/// empty files and unprocessable/oversized files are refused here rather
/// than at the bucket.
Future<ProductImageSource> adminImageSourceOf(
  XFile picked, {
  ImageCompressionPolicy policy = ImageCompressionPolicies.product,
  ImageCompressionService? service,
}) async {
  final size = await picked.length();
  if (size == 0) {
    throw AdminProductException(S.imageIsEmpty);
  }
  if (size > adminImageMaxSourceBytes) {
    throw AdminProductException(S.imageTooLarge);
  }
  final bytes = await _readPickedBytes(picked);
  try {
    final result = await (service ?? defaultImageCompressionService).compress(
      bytes,
      policy,
    );
    if (result.skipped) {
      // Untouched original: keep the established naming/type behaviour so
      // existing flows (and their tests) see the file they picked.
      final type =
          adminImageSniffedType(bytes) ??
          adminImageContentTypeOf(picked.name, picked.mimeType);
      return ProductImageSource.file(
        bytes,
        picked.name,
        type,
        compression: result,
      );
    }
    return ProductImageSource.file(
      result.bytes,
      result.fileNameFor(picked.name),
      result.mimeType,
      compression: result,
    );
  } on ImageCompressionException {
    throw AdminProductException(S.imageTooLarge);
  }
}

/// Reads a picked source with a hard cap even if its length changes after the
/// initial metadata check. A single oversized chunk is rejected before it is
/// copied into the aggregate buffer.
Future<Uint8List> _readPickedBytes(XFile picked) async {
  final builder = BytesBuilder(copy: false);
  var total = 0;
  var offset = 0;
  while (true) {
    var bytesRead = 0;
    await for (final chunk in picked.openRead(
      offset,
      offset + adminImageReadChunkBytes,
    )) {
      if (chunk.length > adminImageMaxSourceBytes - total - bytesRead) {
        throw AdminProductException(S.imageTooLarge);
      }
      bytesRead += chunk.length;
      builder.add(chunk);
    }
    if (bytesRead == 0) break;
    total += bytesRead;
    offset += bytesRead;
  }
  if (total == 0) throw AdminProductException(S.imageIsEmpty);
  return builder.takeBytes();
}

/// The name of a picture whose bytes became JPEG, so the extension of the
/// file in the bucket matches what it holds.
String adminImageJpegName(String fileName) {
  final dot = fileName.lastIndexOf('.');
  final stem = dot > 0 ? fileName.substring(0, dot) : fileName;
  return '$stem.jpg';
}

/// The type of a picture file, from its name and what the device says.
String adminImageContentTypeOf(String fileName, String? mimeType) {
  final name = fileName.trim().toLowerCase();
  if (name.endsWith('.png')) return 'image/png';
  if (name.endsWith('.webp')) return 'image/webp';
  if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
  return mimeType ?? 'image/jpeg';
}
