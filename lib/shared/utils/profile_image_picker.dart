import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'package:new_coffee/core/image_compression/flutter_image_compress_adapter.dart';
import 'package:new_coffee/core/image_compression/image_compression_policy.dart';
import 'package:new_coffee/core/image_compression/image_compression_service.dart';

/// Picks a profile picture and returns the bytes ready to upload.
///
/// The picker is asked for the original file (no `imageQuality`/`maxWidth`
/// hints — platforms apply those inconsistently) and the centralized
/// compression service owns sizing from there: explicit target dimensions,
/// EXIF correction, metadata stripping, verified output. What this returns
/// is exactly what gets stored and previewed, so the avatar on screen is
/// the avatar in the bucket.
///
/// Throws [ImageCompressionException] when the picked file cannot be
/// processed within the avatar policy.
Future<Uint8List?> pickProfileImage({
  ImageSource source = ImageSource.gallery,
  ImageCompressionService? service,
}) async {
  final file = await ImagePicker().pickImage(source: source);
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  final result = await (service ?? defaultImageCompressionService).compress(
    bytes,
    ImageCompressionPolicies.avatar,
  );
  return result.bytes;
}
