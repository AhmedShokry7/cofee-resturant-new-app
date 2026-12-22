import 'package:flutter/foundation.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:moyasar/moyasar.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';

/// Available payment methods.
///
/// Reads the public `payment_methods` view. Whether a method is online, and
/// whether it needs a saved card, comes from the database rather than being
/// assumed in the UI.
abstract class PaymentMethodRepository {
  Future<List<PaymentMethodModel>> activeMethods();
}

class SupabasePaymentMethodRepository implements PaymentMethodRepository {
  SupabasePaymentMethodRepository({
    SupabaseClient? client,
    this.requestTimeout = const Duration(seconds: 15),
  }) : _clientOverride = client;

  final SupabaseClient? _clientOverride;
  final Duration requestTimeout;

  SupabaseClient? get _client =>
      _clientOverride ??
      (SupabaseService.isReady ? SupabaseService.client : null);

  @override
  Future<List<PaymentMethodModel>> activeMethods() async {
    final client = _client;
    if (client == null) {
      throw StateError('Payment methods need a configured Supabase backend.');
    }

    final rows =
        await client
                .from('payment_methods')
                .select()
                .eq('is_active', true)
                .order('sort_order')
                .timeout(requestTimeout)
            as List;
    final methods = [
      for (final row in rows)
        if (row is Map<String, dynamic>) PaymentMethodModel.fromDatabase(row),
    ].where((method) => method.code != 'pos').toList();
    if (methods.any((method) => method.code == 'samsung_pay')) {
      final canCheckSamsungPay =
          MoyasarCheckoutConfig.isConfigured &&
          MoyasarCheckoutConfig.samsungPayServiceId.isNotEmpty &&
          defaultTargetPlatform == TargetPlatform.android &&
          !kIsWeb;
      if (canCheckSamsungPay) {
        final eligible = await SamsungPayEligibility.isEligible(
          PaymentConfig(
            publishableApiKey: MoyasarCheckoutConfig.publishableKey,
            amount: 100,
            description: 'Wallet availability',
            samsungPay: SamsungPayConfig(
              serviceId: MoyasarCheckoutConfig.samsungPayServiceId,
              merchantName: MoyasarCheckoutConfig.merchantName,
            ),
          ),
        ).timeout(requestTimeout).catchError((_) => false);
        for (var i = 0; i < methods.length; i++) {
          if (methods[i].code == 'samsung_pay') {
            methods[i] = methods[i].copyWith(deviceEligible: eligible);
          }
        }
      }
    }
    return methods;
  }
}
