import 'package:http/http.dart' as http;

typedef BackendHealthRequest = Future<http.Response> Function(Uri uri);

/// Checks service reachability without sending credentials or requesting rows.
/// Any HTTP response below 500 proves the gateway answered; DNS, socket,
/// timeout, and server errors keep startup on the explicit offline screen.
Future<bool> isSupabaseReachable(
  String baseUrl, {
  BackendHealthRequest? request,
}) async {
  final uri = Uri.tryParse(
    '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/auth/v1/health',
  );
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return false;

  try {
    final response = await (request ?? http.get)(uri)
        .timeout(const Duration(seconds: 3));
    return response.statusCode < 500;
  } catch (_) {
    return false;
  }
}
