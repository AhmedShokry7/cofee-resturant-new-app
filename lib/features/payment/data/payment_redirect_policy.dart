/// Validates navigation targets supplied by the payment provider before they
/// are opened outside the app or loaded into the embedded 3DS WebView.
abstract final class PaymentRedirectPolicy {
  static Uri? parseMoyasarAppReturn(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'com.newcoffee.customer' ||
        uri.host.toLowerCase() != 'moyasar-return' ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      return null;
    }
    return uri;
  }

  static Uri? parseHttps(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443)) {
      return null;
    }
    return uri;
  }

  static Uri? parseMoyasarTransaction(String raw) {
    final uri = parseHttps(raw);
    return uri?.host.toLowerCase() == 'api.moyasar.com' ? uri : null;
  }

  static bool isCallback(Uri destination, Uri callback) =>
      destination.scheme.toLowerCase() == 'https' &&
      callback.scheme.toLowerCase() == 'https' &&
      destination.host.toLowerCase() == callback.host.toLowerCase() &&
      destination.port == callback.port &&
      destination.path == callback.path &&
      destination.userInfo.isEmpty &&
      callback.userInfo.isEmpty;
}
