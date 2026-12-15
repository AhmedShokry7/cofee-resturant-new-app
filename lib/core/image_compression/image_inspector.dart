/// Header-only image inspection: format, dimensions, alpha, EXIF.
///
/// Everything here reads container headers only — no pixel decoding — so
/// oversized or hostile inputs are rejected before any expensive decode.
library;

import 'dart:typed_data';

import 'package:new_coffee/core/image_compression/image_compression_policy.dart';

/// What the headers of one image say. Fields are null when the container
/// does not declare them (or the header is truncated).
class ImageInspection {
  const ImageInspection({
    required this.format,
    this.width,
    this.height,
    this.hasAlpha = false,
    this.exifOrientation,
    this.hasSensitiveMetadata = false,
    this.hasColorProfile = false,
  });

  final ImageFormatKind format;

  /// Stored dimensions, before EXIF orientation is applied.
  final int? width;
  final int? height;

  /// Whether the container declares an alpha channel.
  final bool hasAlpha;

  /// EXIF orientation (1-8), JPEG only.
  final int? exifOrientation;

  /// Privacy-sensitive metadata is present: EXIF (incl. GPS), XMP, IPTC
  /// (JPEG APP1/APP13, PNG eXIf/text chunks, WebP EXIF/XMP chunks, HEIC
  /// Exif item). A compliant image carrying this must be re-encoded,
  /// never skipped — re-encoding is what strips it.
  final bool hasSensitiveMetadata;

  /// A color profile is present (JPEG APP2 ICC, PNG iCCP, WebP ICCP).
  /// Not privacy-sensitive: an otherwise compliant image with only a
  /// color profile may skip re-encoding, preserving its colors exactly.
  /// (When a re-encode happens for other reasons, the encoders drop the
  /// profile — no encoder available here writes ICC.)
  final bool hasColorProfile;

  /// Any metadata at all (sensitive or color). Kept for callers/tests
  /// that only need the coarse signal.
  bool get hasMetadata => hasSensitiveMetadata || hasColorProfile;

  /// Mirrored EXIF orientations (2/4/5/7) need a flip, not just a
  /// rotation. Android's native encoder reads only `rotationDegrees`
  /// and cannot flip; see the service's mirrored routing.
  bool get hasMirroredOrientation =>
      exifOrientation == 2 ||
      exifOrientation == 4 ||
      exifOrientation == 5 ||
      exifOrientation == 7;

  /// True when EXIF orientation rotates the picture by 90 degrees.
  bool get orientationSwapsAxes {
    final o = exifOrientation;
    return o == 5 || o == 6 || o == 7 || o == 8;
  }

  /// Display width after applying EXIF orientation.
  int? get displayWidth =>
      width == null ? null : (orientationSwapsAxes ? height : width);

  /// Display height after applying EXIF orientation.
  int? get displayHeight =>
      height == null ? null : (orientationSwapsAxes ? width : height);

  int? get pixels =>
      (width == null || height == null) ? null : width! * height!;

  /// Clockwise rotation that makes the picture upright, for a pure
  /// rotation (mirrored orientations 2/4/5/7 also need a flip; this
  /// value covers the common 1/3/6/8 cases). 0 when upright/unknown.
  /// Production encoders do not consume this directly — see the native
  /// adapter's rotation contract — it remains for fallback encoders
  /// and tests.
  int get correctiveRotationDegrees => switch (exifOrientation) {
    3 => 180,
    6 => 90,
    8 => 270,
    _ => 0,
  };
}

bool _bytesMatch(Uint8List b, int at, List<int> sig) {
  if (at < 0 || b.length < at + sig.length) return false;
  for (var i = 0; i < sig.length; i++) {
    if (b[at + i] != sig[i]) return false;
  }
  return true;
}

bool _asciiAt(Uint8List b, int at, String s) {
  if (at < 0 || b.length < at + s.length) return false;
  for (var i = 0; i < s.length; i++) {
    if (b[at + i] != s.codeUnitAt(i)) return false;
  }
  return true;
}

int _be16(Uint8List b, int at) => (b[at] << 8) | b[at + 1];
int _be32(Uint8List b, int at) =>
    (b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3];
int _le16(Uint8List b, int at) => b[at] | (b[at + 1] << 8);
int _le32(Uint8List b, int at) =>
    b[at] | (b[at + 1] << 8) | (b[at + 2] << 16) | (b[at + 3] << 24);

/// Sniffs and measures [bytes] from headers only. Never throws.
ImageInspection inspectImage(Uint8List bytes) {
  if (_bytesMatch(bytes, 0, const [0xFF, 0xD8, 0xFF])) return _jpeg(bytes);
  if (_bytesMatch(bytes, 0, const [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ])) {
    return _png(bytes);
  }
  if (_asciiAt(bytes, 0, 'RIFF') && _asciiAt(bytes, 8, 'WEBP')) {
    return _webp(bytes);
  }
  if (_asciiAt(bytes, 0, 'GIF8')) return _gif(bytes);
  if (_asciiAt(bytes, 0, 'BM') && bytes.length >= 26) return _bmp(bytes);
  if (_heicBrand(bytes) != null) return _heic(bytes);
  // SVG is text: a leading '<' after optional BOM/whitespace/XML prolog.
  if (_looksLikeSvg(bytes)) {
    return const ImageInspection(
      format: ImageFormatKind.svg,
      hasSensitiveMetadata: true,
    );
  }
  if (_bytesMatch(bytes, 0, const [0x25, 0x50, 0x44, 0x46])) {
    return const ImageInspection(
      format: ImageFormatKind.pdf,
      hasSensitiveMetadata: true,
    );
  }
  return const ImageInspection(format: ImageFormatKind.unknown);
}

ImageInspection _jpeg(Uint8List b) {
  int? width, height, orientation;
  var hasSensitive = false;
  var hasColor = false;
  var at = 2; // past SOI
  while (at + 4 <= b.length) {
    if (b[at] != 0xFF) break;
    final marker = b[at + 1];
    if (marker == 0xD9 || marker == 0xDA) break; // EOI / SOS: no more headers
    final len = _be16(b, at + 2);
    if (len < 2) break;
    final segEnd = at + 2 + len;
    if (marker == 0xE1 || marker == 0xE2 || marker == 0xED) {
      // APP1 (EXIF/XMP) and APP13 (Photoshop IRB, incl. IPTC) are
      // privacy-sensitive; APP2 is an ICC color profile (not
      // sensitive — skipping preserves colors). APP0 (JFIF)
      // deliberately counts as neither: benign identifier header
      // present in nearly every JPEG, including encoder output.
      if (marker == 0xE2) {
        hasColor = true;
      } else {
        hasSensitive = true;
      }
      if (marker == 0xE1 && _asciiAt(b, at + 4, 'Exif')) {
        orientation ??= _exifOrientation(b, at + 10, segEnd);
      }
    }
    if ((marker >= 0xC0 && marker <= 0xC3) ||
        marker == 0xC5 ||
        marker == 0xC6 ||
        marker == 0xC7 ||
        marker == 0xC9 ||
        marker == 0xCA ||
        marker == 0xCB ||
        marker == 0xCD ||
        marker == 0xCE ||
        marker == 0xCF) {
      if (segEnd <= b.length && at + 9 <= b.length) {
        height = _be16(b, at + 5);
        width = _be16(b, at + 7);
      }
      break;
    }
    at = segEnd;
  }
  return ImageInspection(
    format: ImageFormatKind.jpeg,
    width: width,
    height: height,
    exifOrientation: orientation,
    hasSensitiveMetadata: hasSensitive,
    hasColorProfile: hasColor,
  );
}

/// Reads orientation tag 0x0112 from a TIFF block starting at [tiffStart].
int? _exifOrientation(Uint8List b, int tiffStart, int segEnd) {
  try {
    if (tiffStart + 8 > segEnd || tiffStart + 8 > b.length) return null;
    final little = b[tiffStart] == 0x49 && b[tiffStart + 1] == 0x49;
    final big = b[tiffStart] == 0x4D && b[tiffStart + 1] == 0x4D;
    if (!little && !big) return null;
    int u16(int at) => little ? _le16(b, at) : _be16(b, at);
    int u32(int at) => little ? _le32(b, at) : _be32(b, at);
    if (u16(tiffStart + 2) != 42) return null;
    final ifd = tiffStart + u32(tiffStart + 4);
    if (ifd + 2 > segEnd || ifd + 2 > b.length) return null;
    final count = u16(ifd);
    for (var i = 0; i < count; i++) {
      final entry = ifd + 2 + i * 12;
      if (entry + 12 > b.length) break;
      if (u16(entry) == 0x0112) {
        final v = u16(entry + 8);
        return (v >= 1 && v <= 8) ? v : null;
      }
    }
  } catch (_) {
    return null; // A malformed EXIF must never fail inspection.
  }
  return null;
}

ImageInspection _png(Uint8List b) {
  if (b.length < 33) {
    return const ImageInspection(format: ImageFormatKind.png);
  }
  final width = _be32(b, 16);
  final height = _be32(b, 20);
  final colorType = b[25];
  var hasAlpha = colorType == 4 || colorType == 6;
  var hasSensitive = false;
  var hasColor = false;
  // Walk chunk headers (length+type only): tRNS implies alpha; eXIf and
  // text chunks (tEXt/zTXt/iTXt, incl. XML XMP in iTXt) are sensitive;
  // iCCP is a color profile only.
  var at = 8;
  while (at + 8 <= b.length) {
    final len = _be32(b, at);
    if (_asciiAt(b, at + 4, 'tRNS')) hasAlpha = true;
    if (_asciiAt(b, at + 4, 'eXIf') ||
        _asciiAt(b, at + 4, 'tEXt') ||
        _asciiAt(b, at + 4, 'zTXt') ||
        _asciiAt(b, at + 4, 'iTXt')) {
      hasSensitive = true;
    }
    if (_asciiAt(b, at + 4, 'iCCP')) hasColor = true;
    if (_asciiAt(b, at + 4, 'IDAT') || _asciiAt(b, at + 4, 'IEND')) break;
    if (len > 0x7FFFFFFF) break;
    at += 12 + len;
  }
  return ImageInspection(
    format: ImageFormatKind.png,
    width: width,
    height: height,
    hasAlpha: hasAlpha,
    hasSensitiveMetadata: hasSensitive,
    hasColorProfile: hasColor,
  );
}

ImageInspection _webp(Uint8List b) {
  int? width, height;
  var hasAlpha = false;
  var hasSensitive = false;
  var hasColor = false;
  var at = 12;
  // Scan every chunk header (sizes let us skip payloads): dims/alpha
  // come from VP8X/VP8/VP8L; ICCP is a color profile; EXIF and XMP
  // chunks are privacy-sensitive metadata.
  var guard = 0;
  while (at + 8 <= b.length && guard++ < 64) {
    final chunk = String.fromCharCodes(b.sublist(at, at + 4));
    final size = _le32(b, at + 4);
    final data = at + 8;
    switch (chunk) {
      case 'VP8X':
        if (width == null && data + 10 <= b.length) {
          hasAlpha = (b[data] & 0x10) != 0; // alpha flag in feature bits
          width = 1 + _le24(b, data + 4);
          height = 1 + _le24(b, data + 7);
        }
      case 'VP8 ':
        if (width == null && data + 10 <= b.length) {
          // Lossy frame: 3-byte tag, 3-byte magic, 14-bit dimensions.
          width = _le16(b, data + 6) & 0x3FFF;
          height = _le16(b, data + 8) & 0x3FFF;
        }
      case 'VP8L':
        if (width == null) {
          // Packed 32-bit field after the 0x2F signature: dims + alpha.
          hasAlpha = true;
          if (data + 5 <= b.length) {
            final packed = _le32(b, data + 1);
            width = (packed & 0x3FFF) + 1;
            height = ((packed >> 14) & 0x3FFF) + 1;
            hasAlpha = ((packed >> 28) & 1) != 0;
          }
        }
      case 'ICCP':
        hasColor = true;
      case 'EXIF':
      case 'XMP ':
        hasSensitive = true;
    }
    if (size > b.length) break;
    at = data + size + (size.isOdd ? 1 : 0);
  }
  return ImageInspection(
    format: ImageFormatKind.webp,
    width: width,
    height: height,
    hasAlpha: hasAlpha,
    hasSensitiveMetadata: hasSensitive,
    hasColorProfile: hasColor,
  );
}

int _le24(Uint8List b, int at) => b[at] | (b[at + 1] << 8) | (b[at + 2] << 16);

ImageInspection _gif(Uint8List b) {
  int? width, height;
  if (b.length >= 10) {
    width = _le16(b, 6);
    height = _le16(b, 8);
  }
  return ImageInspection(
    format: ImageFormatKind.gif,
    width: width,
    height: height,
    hasAlpha: true,
  );
}

ImageInspection _bmp(Uint8List b) {
  if (b.length < 26) return const ImageInspection(format: ImageFormatKind.bmp);
  return ImageInspection(
    format: ImageFormatKind.bmp,
    width: _le32(b, 18),
    height: _le32(b, 22).abs(),
  );
}

/// Returns the HEIF brand when [b] is an ISO-BMFF HEIC/HEIF file.
String? _heicBrand(Uint8List b) {
  if (b.length < 12 || !_asciiAt(b, 4, 'ftyp')) return null;
  final brand = String.fromCharCodes(b.sublist(8, 12));
  const heicBrands = {
    'heic',
    'heix',
    'hevc',
    'hevx',
    'heim',
    'heis',
    'hevm',
    'hevs',
    'mif1',
    'mif2',
    'msf1',
    'avif',
    'avis',
  };
  return heicBrands.contains(brand) ? brand : null;
}

ImageInspection _heic(Uint8List b) {
  // ispe box: <size 4><'ispe'><version/flags 4><reserved 4><w 4><h 4>
  int? width, height;
  var i = 0;
  while (i + 8 < b.length && i < 2 * 1024 * 1024) {
    if (_asciiAt(b, i, 'ispe') && i + 20 <= b.length) {
      width = _be32(b, i + 12);
      height = _be32(b, i + 16);
      break;
    }
    i++;
  }
  return ImageInspection(
    format: ImageFormatKind.heic,
    width: width,
    height: height,
    hasSensitiveMetadata: true,
  );
}

bool _looksLikeSvg(Uint8List b) {
  var i = 0;
  if (_bytesMatch(b, 0, const [0xEF, 0xBB, 0xBF])) i = 3;
  // Skip whitespace and an optional XML prolog / DOCTYPE-ish prefix, then
  // require an '<svg' tag near the start. Text inspection only: SVG is
  // never decoded or re-encoded by the pipeline.
  final head = String.fromCharCodes(
    b.sublist(i, b.length < i + 512 ? b.length : i + 512),
  );
  final lower = head.toLowerCase();
  final tagAt = lower.indexOf('<svg');
  if (tagAt < 0) return false;
  final before = lower.substring(0, tagAt);
  return before.trim().isEmpty ||
      before.contains('<?xml') ||
      before.contains('<!doctype') ||
      before.contains('<!--');
}

/// The file name for bytes of [format] derived from an original [name]:
/// same stem, corrected extension. Falls back to a plain stem + extension
/// for extension-less names.
String imageFileNameWithFormat(String name, ImageFormatKind format) {
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final ext = format.extension.isEmpty ? 'jpg' : format.extension;
  return '$stem.$ext';
}

/// Compact byte-size rendering for admin-facing summaries ("1.2 MB").
String formatImageBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
