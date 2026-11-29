import 'package:new_coffee/features/payment/data/model/saved_card_model.dart';
import 'package:new_coffee/features/payment/data/repositories/saved_cards_repository.dart';

/// Keeps subscription checkout widget tests isolated from a live card vault.
class EmptySavedCardsRepository implements SavedCardsRepository {
  @override
  Future<List<SavedCardModel>> listSavedCards() async => const [];

  @override
  Future<SavedCardModel> saveCard({
    required String number,
    required String expiryMonth,
    required String expiryYear,
    required String cvv,
    required String holderName,
  }) => throw UnimplementedError();

  @override
  Future<void> deleteSavedCard(String id) => throw UnimplementedError();

  @override
  Future<void> setDefaultCard(String id) => throw UnimplementedError();
}
