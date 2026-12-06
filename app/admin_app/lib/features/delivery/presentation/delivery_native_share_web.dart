import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<bool> shareDeliveryText(String text) async {
  final data = web.ShareData(text: text);
  final navigator = web.window.navigator;
  if (!navigator.canShare(data)) return false;
  try {
    await navigator.share(data).toDart;
    return true;
  } catch (_) {
    return false;
  }
}
