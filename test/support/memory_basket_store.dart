import 'package:producer_basket/features/basket/domain/basket.dart';
import 'package:producer_basket/features/basket/domain/basket_repository.dart';

class MemoryBasketStore implements BasketStore {
  Catalogue? catalogue;
  Checkout snapshot = (intent: null, receipt: null);
  bool failWrites = false;

  @override
  Future<Catalogue?> cached() async => catalogue;

  @override
  Future<void> cache(Catalogue data) async => catalogue = data;

  @override
  Future<Checkout> checkout() async => snapshot;

  @override
  Future<void> saveCheckout(Checkout value) async {
    if (failWrites) {
      throw const FormatException('Fixture storage is unavailable');
    }
    snapshot = value;
  }
}
