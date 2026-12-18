import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('web image URLs are view parameters, not permanent factory keys', () {
    final implementation = File(
      'lib${Platform.pathSeparator}shared${Platform.pathSeparator}widgets'
      '${Platform.pathSeparator}db_image_network_dom.dart',
    ).readAsStringSync();

    expect(
      implementation,
      contains("static const String _viewType = 'db-network-image';"),
    );
    expect(implementation, contains('static bool _factoryRegistered = false;'));
    expect(
      implementation,
      contains('ui_web.platformViewRegistry.registerViewFactory('),
    );
    expect(
      implementation,
      contains(
        'static web.Element _createImageElement(int viewId, {Object? params})',
      ),
    );
    expect(implementation, contains("'url': widget.url"));
    expect(implementation, isNot(contains('Map<String, String> _registered')));
  });
}
