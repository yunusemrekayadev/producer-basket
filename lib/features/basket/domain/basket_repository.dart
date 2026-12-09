import 'basket.dart';

abstract interface class BasketRepository {
  bool get demo;
  Future<Result<Catalogue>> fetch();
  Future<Result<Receipt>> submit(Intent intent);
}

typedef Checkout = ({Intent? intent, Receipt? receipt});

abstract interface class BasketStore {
  Future<Catalogue?> cached();
  Future<void> cache(Catalogue data);
  Future<Checkout> checkout();
  Future<void> saveCheckout(Checkout value);
}
