import 'dart:convert';

import 'package:functions_client/functions_client.dart';
import 'package:new_coffee/core/services/supabase_service.dart';

/// عميل لاستدعاء Edge Function لتقليل المعدل (Rate Limiting) قبل عمليات
/// الكتابة الحساسة. البحث يطبّق حدّه داخل `catalog-search` حتى لا يكون
/// الفحص السابق للطلب قابلاً للتجاوز.
///
/// يتم استدعاء الدالة عبر Supabase Edge Functions كفحص مبكر لتحسين تجربة
/// المستخدم. تظل قاعدة البيانات هي حد الإنفاذ الموثوق عند عمليات الكتابة.
class RateLimitClient {
  RateLimitClient._();

  static final RateLimitClient _instance = RateLimitClient._();

  factory RateLimitClient() => _instance;

  /// التحقق من إمكانية تنفيذ [endpoint] للمستخدم الحالي.
  ///
  /// يعيد [true] إذا كان مسموحاً، [false] إذا تجاوز الحد أو تعذر التحقق منه.
  /// إذا لم يكن Supabase مهيأً محلياً، لا يوجد مسار خادمي يمكن فحصه.
  Future<bool> check(String endpoint) async {
    if (!SupabaseService.isReady) return true;

    final result = await checkForDatabaseEnforcedEndpoint(endpoint);
    // Public catalogue routes intentionally allow guests: they have no
    // authenticated quota identity for this preflight. Protected mutations
    // remain safe because their authoritative database RPC checks auth and
    // applies its own quota.
    return result == RateLimitCheckResult.allowed ||
        result == RateLimitCheckResult.unauthenticated;
  }

  /// Checks an Edge preflight whose authoritative limit is also enforced by
  /// the database transaction. Only an explicit quota denial should stop the
  /// operation; an unavailable preflight falls through to the database RPC,
  /// which applies the trusted limit atomically with the write.
  Future<RateLimitCheckResult> checkForDatabaseEnforcedEndpoint(
    String endpoint,
  ) async {
    if (!SupabaseService.isReady) return RateLimitCheckResult.unavailable;

    final client = SupabaseService.client;

    try {
      final response = await client.functions
          .invoke(
            'rate-limit',
            body: <String, dynamic>{
              // The bucket is derived from the caller's identity by the function
              // itself, from the token the platform attaches. A user id in the
              // body is ignored there on purpose: a caller that may name another
              // customer could exhaust their quota.
              'endpoint': endpoint,
              'cost': 1,
            },
            // أن الوصول إلى هذا المسار يتطلب مصادقة؛ Supabase يرفق JWT تلقائيًا.
          )
          .timeout(const Duration(seconds: 5));

      final data = _asJsonMap(response.data);
      if (data == null) return RateLimitCheckResult.unavailable;
      if (data['allowed'] == true) return RateLimitCheckResult.allowed;
      if (response.status == 429 || data['error'] == 'Too many requests') {
        return RateLimitCheckResult.denied;
      }
      return RateLimitCheckResult.unavailable;
    } on FunctionException catch (error) {
      if (error.status == 429) return RateLimitCheckResult.denied;
      if (error.status == 401) return RateLimitCheckResult.unauthenticated;
      return RateLimitCheckResult.unavailable;
    } catch (_) {
      return RateLimitCheckResult.unavailable;
    }
  }

  /// Reads the JSON body of an Edge Function response.
  ///
  /// `functions.invoke` already decodes a JSON response: `data` is the parsed
  /// body, not a raw string. The old code did `jsonDecode(response.data as
  /// String)`, which threw
  ///
  ///     type '_Map<String, dynamic>' is not a subtype of type 'String' in type cast
  ///
  /// on every successful call and made every search fail. A body that is still
  /// a string is handled too, so the helper keeps working if the function ever
  /// answers with a non-JSON content type.
  static Map<String, dynamic>? _asJsonMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) {
      return data.map((key, value) => MapEntry(key.toString(), value));
    }
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          return decoded.map((key, value) => MapEntry(key.toString(), value));
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}

enum RateLimitCheckResult { allowed, denied, unauthenticated, unavailable }
