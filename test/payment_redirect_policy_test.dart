import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/data/payment_redirect_policy.dart';

void main() {
  group('payment provider redirect URLs', () {
    test('accepts only the registered Moyasar app return URI', () {
      expect(
        PaymentRedirectPolicy.parseMoyasarAppReturn(
          'com.newcoffee.customer://moyasar-return?id=fixture&status=paid',
        ),
        isNotNull,
      );
      for (final url in <String>[
        'com.newcoffee.customer://auth-callback?code=fixture',
        'com.newcoffee.customer://moyasar-return.attacker.example',
        'com.newcoffee.customer://user@moyasar-return',
        'com.attacker.customer://moyasar-return',
        'https://moyasar-return.example/return',
      ]) {
        expect(
          PaymentRedirectPolicy.parseMoyasarAppReturn(url),
          isNull,
          reason: url,
        );
      }
    });

    test(
      'starts 3DS only at Moyasar while allowing HTTPS issuer redirects',
      () {
        expect(
          PaymentRedirectPolicy.parseMoyasarTransaction(
            'https://api.moyasar.com/v1/transaction_auths/fixture',
          ),
          isNotNull,
        );
        expect(
          PaymentRedirectPolicy.parseMoyasarTransaction(
            'https://attacker.example/v1/transaction_auths/fixture',
          ),
          isNull,
        );
        expect(
          PaymentRedirectPolicy.parseMoyasarTransaction(
            'https://api.moyasar.com.attacker.example/3ds',
          ),
          isNull,
        );
      },
    );
    test('accepts HTTPS issuer destinations', () {
      expect(
        PaymentRedirectPolicy.parseHttps('https://issuer.example/3ds?id=1'),
        Uri.parse('https://issuer.example/3ds?id=1'),
      );
      expect(
        PaymentRedirectPolicy.parseHttps('https://issuer.example:443/3ds'),
        Uri.parse('https://issuer.example:443/3ds'),
      );
    });

    test('rejects non-HTTPS and ambiguous destinations', () {
      for (final url in <String>[
        'javascript:alert(1)',
        'http://issuer.example/3ds',
        'https:///missing-host',
        'https://user:password@issuer.example/3ds',
        'https://issuer.example:8443/3ds',
        'not a url',
      ]) {
        expect(PaymentRedirectPolicy.parseHttps(url), isNull, reason: url);
      }
    });
  });

  group('3DS callback matching', () {
    final callback = Uri.parse('https://checkout.example/payment/complete');

    test('requires the configured HTTPS origin and exact callback path', () {
      expect(
        PaymentRedirectPolicy.isCallback(
          Uri.parse('https://checkout.example/payment/complete?status=paid'),
          callback,
        ),
        isTrue,
      );
      expect(
        PaymentRedirectPolicy.isCallback(
          Uri.parse('https://checkout.example/other?status=paid'),
          callback,
        ),
        isFalse,
      );
      expect(
        PaymentRedirectPolicy.isCallback(
          Uri.parse('http://checkout.example/payment/complete?status=paid'),
          callback,
        ),
        isFalse,
      );
      expect(
        PaymentRedirectPolicy.isCallback(
          Uri.parse('https://attacker.example/payment/complete?status=paid'),
          callback,
        ),
        isFalse,
      );
    });
  });
}
