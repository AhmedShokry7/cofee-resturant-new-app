import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/observability/safe_diagnostics.dart';

void main() {
  test(
    'backend RPC diagnostics retain safe codes and redact unknown messages',
    () {
      final output = <String>[];
      final previousDebugPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        if (message != null) output.add(message);
      };
      addTearDown(() => debugPrint = previousDebugPrint);

      SafeDiagnostics.recordBackendRpcFailure(
        rpcName: 'place_order_with_quote',
        httpStatus: null,
        sqlState: '42501',
        message: 'verified phone required',
        requestId: null,
      );
      SafeDiagnostics.recordBackendRpcFailure(
        rpcName: 'place_order_with_quote',
        httpStatus: 403,
        sqlState: '42501',
        message: 'user data must not appear in diagnostics',
        requestId: '01a27a05-30c3-78ce-90f5-e6048946ac9c',
      );

      expect(output, hasLength(2));
      expect(output.first, contains('rpc=place_order_with_quote'));
      expect(output.first, contains('sqlstate=42501'));
      expect(output.first, contains('message="verified phone required"'));
      expect(output.first, contains('http_status=unavailable'));
      expect(output.first, contains('request_id=unavailable'));
      expect(output.last, contains('http_status=403'));
      expect(
        output.last,
        contains('request_id=01a27a05-30c3-78ce-90f5-e6048946ac9c'),
      );
      expect(output.last, contains('message="redacted"'));
      expect(output.join('\n'), isNot(contains('user data')));
    },
  );
}
