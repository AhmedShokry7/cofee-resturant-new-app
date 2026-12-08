import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import 'package:admin_app/core/catalog/admin_product_exception.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/core/services/admin_image_bytes.dart';

/// The longest edge a picked picture keeps.
///
/// The browser of the dashboard resizes the picked file on the main thread:
/// a phone picture of twelve megapixels needs a canvas that big before the
/// dashboard even sees its bytes, and the tab is dropped before that work
/// ends. Keeping the edge bounded makes the picture small enough to open,
/// preview and upload, and it is still far above any space the panel shows it
/// in.
const int adminImageMaxEdge = 2048;

/// Maximum encoded bytes read from a picked file before decoding or resizing.
///
/// The source may be larger than the 5 MiB bucket limit so it can be shrunk,
/// but an unexpectedly large source is rejected before loading it in memory.
const int adminImageMaxSourceBytes = 32 * 1024 * 1024;

/// Maximum bytes requested from the picked-file source in one read operation.
const int adminImageReadChunkBytes = 1024 * 1024;

/// The quality the picture is re-encoded at when it is shrunk.
const int adminImageQuality = 85;

/// Picks a picture from the device and requests a dashboard-sized copy.
///
/// Pickers may ignore their resize hints or return originals. The source-size
/// and decode limits below bound those paths before upload. Returns null when
/// the admin closes the picker.
Future<ProductImageSource?> pickAdminImage({
  ImageSource source = ImageSource.gallery,
  Future<XFile?> Function()? pickFile,
}) async {
  final picked =
      await (pickFile?.call() ??
          ImagePicker().pickImage(
            source: source,
            maxWidth: adminImageMaxEdge.toDouble(),
            maxHeight: adminImageMaxEdge.toDouble(),
            imageQuality: adminImageQuality,
          ));
  if (picked == null) return null;
  return adminImageSourceOf(picked);
}

/// The bytes of a picked file, as the source of a picture.
///
/// The type comes from the bytes, not from the name: a picker may re-encode a
/// picture while keeping the original name. A source larger than the bucket
/// limit is re-encoded here; if its encoded size, decoded dimensions, or
/// format exceed the explicit processing bounds, it is refused.
Future<ProductImageSource> adminImageSourceOf(XFile picked) async {
  final size = await picked.length();
  if (size == 0) {
    throw AdminProductException(S.imageIsEmpty);
  }
  if (size > adminImageMaxSourceBytes) {
    throw AdminProductException(S.imageTooLarge);
  }
  final bytes = await _readPickedBytes(picked);
  final type =
      adminImageSniffedType(bytes) ??
      adminImageContentTypeOf(picked.name, picked.mimeType);
  if (bytes.length <= adminImageMaxBytes) {
    return ProductImageSource.file(bytes, picked.name, type);
  }

  final shrunk = await compute(_shrinkPicked, bytes);
  if (shrunk == null || shrunk.length > adminImageMaxBytes) {
    throw AdminProductException(S.imageTooLarge);
  }
  return ProductImageSource.file(
    shrunk,
    adminImageJpegName(picked.name),
    'image/jpeg',
  );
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

/// The shrink runs away from the interface thread where the dashboard can be
/// touched while a big picture is decoded.
Uint8List? _shrinkPicked(Uint8List bytes) =>
    adminImageShrinkToJpeg(bytes, adminImageQuality);
