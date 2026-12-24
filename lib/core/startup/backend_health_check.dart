import 'package:http/http.dart' as http;

typedef BackendHealthRequest = Future<http.Response> Function(Uri uri);

/// Checks service reachability without sending credentials or requesting rows.
/// Any HTTP response below 500 proves the gateway answered. Retry one transient
/// failure before showing offline; both attempts are individually bounded so
/// persistent DNS, socket, timeout and server failures still terminate.
Future<bool> isSupabaseReachable(
  String baseUrl, {
  BackendHealthRequest? request,
}) async {
  final uri = Uri.tryParse(
    '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/auth/v1/health',
  );
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;

  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      final response = await (request ?? http.get)(uri)
          .timeout(const Duration(seconds: 3));
      if (response.statusCode < 500) return true;
    } catch (_) {
      // A cold or dropped connection can fail while the next request succeeds.
    }
  }
  return false;
}
