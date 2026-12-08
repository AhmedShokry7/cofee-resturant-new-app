import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import 'package:admin_app/core/catalog/admin_product_exception.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/core/services/admin_image_bytes.dart';
import 'package:admin_app/core/services/admin_image_picker.dart';

/// A file of the device, as the picker hands it over.
Future<XFile> _write(String name, List<int> bytes, {String? mime}) async {
  final directory = await Directory.systemTemp.createTemp('admin_picker');
  final file = File('${directory.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(bytes);
  return XFile(file.path, mimeType: mime);
}

class _GrowingXFile extends XFile {
  _GrowingXFile() : super('growing.jpg');

  int largestReadBytes = 0;

  @override
  String get name => 'growing.jpg';

  @override
  String? get mimeType => 'image/jpeg';

  @override
  Future<int> length() async => 1;

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    const sourceLength = 33 * 1024 * 1024;
    final from = start ?? 0;
    final requestedEnd = end ?? sourceLength;
    final to = requestedEnd < sourceLength ? requestedEnd : sourceLength;
    if (from >= to) return;
    largestReadBytes = to - from;
    yield Uint8List(largestReadBytes);
  }
}

void main() {
  test('the type of a picture comes from the name of its file', () {
    expect(adminImageContentTypeOf('photo.PNG', null), 'image/png');
    expect(adminImageContentTypeOf('photo.webp', null), 'image/webp');
    expect(adminImageContentTypeOf('photo.jpeg', null), 'image/jpeg');
    expect(adminImageContentTypeOf('photo.jpg', null), 'image/jpeg');
  });

  test('a name that says nothing leaves the device to speak', () {
    expect(adminImageContentTypeOf('photo', 'image/webp'), 'image/webp');
    expect(adminImageContentTypeOf('photo', null), 'image/jpeg');
  });

  test('a picked file becomes the source of a picture', () async {
    final source = await adminImageSourceOf(
      await _write('coffee.png', <int>[1, 2, 3], mime: 'image/png'),
    );

    expect(source.isLink, isFalse);
    expect(source.bytes, Uint8List.fromList(<int>[1, 2, 3]));
    expect(source.fileName, 'coffee.png');
    expect(source.contentType, 'image/png');
  });

  test('the bytes decide the type when the name lies', () {
    // The browser re-encodes a picture it shrinks and keeps the name of the
    // original file, so a file named .bmp can hold PNG bytes.
    final pngBytes = Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47]);
    expect(adminImageSniffedType(pngBytes), 'image/png');
    expect(
      adminImageSniffedType(Uint8List.fromList(<int>[0xff, 0xd8, 0x00, 0x10])),
      'image/jpeg',
    );
    expect(adminImageSniffedType(Uint8List.fromList(<int>[1, 2])), isNull);
    expect(adminImageContentTypeOf('logo.bmp', null), isNot('image/png'));
  });

  test('a picture the browser left as a big PNG is shrunk to a JPEG', () {
    // A flat PNG encodes small, so the shrink is checked on its output: it
    // must be a JPEG the bucket accepts, not the bytes it was handed.
    final picture = img.Image(width: 64, height: 64)
      ..setPixel(0, 0, img.ColorRgb8(10, 200, 40));
    final shrunk = adminImageShrinkToJpeg(
      Uint8List.fromList(img.encodePng(picture)),
      85,
    );

    expect(shrunk, isNotNull);
    expect(adminImageSniffedType(shrunk!), 'image/jpeg');
  });

  test('a picture over the decoded pixel budget is refused', () {
    final picture = img.Image(width: 64, height: 64);
    final bytes = Uint8List.fromList(img.encodePng(picture));
    // PNG IHDR dimensions are big-endian at offsets 16 and 20.
    final width = adminImageMaxDecodePixels + 1;
    bytes[16] = (width >> 24) & 0xff;
    bytes[17] = (width >> 16) & 0xff;
    bytes[18] = (width >> 8) & 0xff;
    bytes[19] = width & 0xff;

    expect(adminImageShrinkToJpeg(bytes, 85), isNull);
  });

  test(
    'large landscape and portrait pictures keep their source proportions',
    () {
      final landscape = img.Image(width: 1800, height: 900);
      final portrait = img.Image(width: 900, height: 1800);
      final resizedLandscape = img.decodeImage(
        adminImageShrinkToJpeg(
          Uint8List.fromList(img.encodePng(landscape)),
          85,
        )!,
      )!;
      final resizedPortrait = img.decodeImage(
        adminImageShrinkToJpeg(
          Uint8List.fromList(img.encodePng(portrait)),
          85,
        )!,
      )!;

      expect(resizedLandscape.width, 1536);
      expect(resizedLandscape.height * 2, resizedLandscape.width);
      expect(resizedPortrait.width * 2, resizedPortrait.height);
      expect(resizedPortrait.height, 1536);
    },
  );

  test('the file of a shrunk picture is named for what it holds', () {
    expect(adminImageJpegName('photo.png'), 'photo.jpg');
    expect(adminImageJpegName('photo'), 'photo.jpg');
    expect(adminImageJpegName('my.coffee.jpeg'), 'my.coffee.jpg');
  });

  test('a file with nothing in it is refused', () async {
    await expectLater(
      adminImageSourceOf(await _write('empty.jpg', <int>[])),
      throwsA(
        isA<AdminProductException>().having(
          (e) => e.message,
          'message',
          S.imageIsEmpty,
        ),
      ),
    );
  });

  test('a picture too big to shrink is refused', () async {
    await expectLater(
      adminImageSourceOf(
        await _write(
          'huge.jpg',
          List<int>.filled(adminImageMaxBytes + 1, 7),
          mime: 'image/jpeg',
        ),
      ),
      throwsA(
        isA<AdminProductException>().having(
          (e) => e.message,
          'message',
          S.imageTooLarge,
        ),
      ),
    );
  });

  test('a source over the bounded read size is refused', () async {
    final file = await _write(
      'oversized-source.jpg',
      List<int>.filled(adminImageMaxSourceBytes + 1, 7),
    );
    await expectLater(
      adminImageSourceOf(file),
      throwsA(
        isA<AdminProductException>().having(
          (e) => e.message,
          'message',
          S.imageTooLarge,
        ),
      ),
    );
  });

  test(
    'a source that grows after its metadata check remains bounded',
    () async {
      final growingFile = _GrowingXFile();
      await expectLater(
        adminImageSourceOf(growingFile),
        throwsA(
          isA<AdminProductException>().having(
            (e) => e.message,
            'message',
            S.imageTooLarge,
          ),
        ),
      );
      expect(growingFile.largestReadBytes, adminImageReadChunkBytes);
    },
  );

  test('closing the picker gives nothing, a file gives its source', () async {
    expect(await pickAdminImage(pickFile: () async => null), isNull);

    final source = await pickAdminImage(
      pickFile: () => _write('latte.jpg', <int>[4, 5], mime: 'image/jpeg'),
    );
    expect(source?.fileName, 'latte.jpg');
    expect(source?.contentType, 'image/jpeg');
  });
}
