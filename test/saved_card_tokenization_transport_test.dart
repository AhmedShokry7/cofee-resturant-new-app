import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/data/repositories/saved_cards_repository.dart';

void main() {
  group('card tokenization transport', () {
    test(
      'bounds a stalled provider request and returns a safe retryable error',
      () async {
        final pending = Completer<void>();
        var cancelled = false;

        await expectLater(
          requestCardToken(
            () => pending.future,
            timeout: const Duration(milliseconds: 1),
            onTimeout: () => cancelled = true,
          ),
          throwsA(
            isA<SaveCardException>()
                .having(
                  (error) => error.failure,
                  'failure',
                  SaveCardFailure.temporary,
                )
                .having(
                  (error) => error.message,
                  'message',
                  isNot(contains('PAN')),
                ),
          ),
        );
        expect(cancelled, isTrue);
      },
    );

    test('returns successful provider responses unchanged', () async {
      final response = Object();

      expect(await requestCardToken(() async => response), same(response));
    });

    test('does not continue a 3DS flow in a different signed-in account', () {
      expect(
        () => requireSavedCardOwnerSession('customer-a', 'customer-b'),
        throwsA(
          isA<SaveCardException>().having(
            (error) => error.failure,
            'failure',
            SaveCardFailure.notSignedIn,
          ),
        ),
      );
      expect(
        () => requireSavedCardOwnerSession('customer-a', 'customer-a'),
        returnsNormally,
      );
    });
  });
}
