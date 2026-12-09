import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:producer_basket/features/basket/data/repositories.dart';
import 'package:producer_basket/features/basket/domain/basket.dart';
import 'package:producer_basket/features/basket/domain/basket_repository.dart';
import 'package:producer_basket/features/basket/presentation/basket_cubit.dart';

import 'support/memory_basket_store.dart';

void main() {
  test(
    'keeps the original checkout after a lost response and restart',
    () async {
      final store = MemoryBasketStore();
      final wrapped = _LostResponseRepository();
      final first = BasketCubit(wrapped, store);
      await first.start();
      first.change(first.state.window!.products.first, 1);
      expect(await first.place(), isFalse);
      expect(first.state.pending, isTrue);
      final original = store.snapshot.intent!;
      expect(original.key, matches(RegExp(r'^[a-f0-9]{64}$')));
      await first.close();

      final restarted = BasketCubit(wrapped, store);
      addTearDown(restarted.close);
      await restarted.start();
      expect(restarted.state.checkout.intent?.key, original.key);
      expect(restarted.state.lines.single.quantity, 1);
      expect(await restarted.place(), isTrue);
      expect(store.snapshot.intent, isNull);
      expect(store.snapshot.receipt?.code, wrapped.receipt?.code);
      expect(wrapped.sentKeys, [original.key, original.key]);
      expect(restarted.state.window!.products.first.stock, 7);
    },
  );

  test('blocks a new offline order and sends nothing until protected storage is writable', () async {
    final repository = DemoBasketRepository();
    final store = MemoryBasketStore()..failWrites = true;
    final cubit = BasketCubit(repository, store);
    addTearDown(cubit.close);
    await cubit.start();
    await cubit.simulateOffline(true);
    cubit.change(cubit.state.window!.products.first, 1);
    expect(cubit.state.fresh, isFalse);
    expect(await cubit.place(), isFalse);
    await cubit.simulateOffline(false);
    expect(await cubit.place(), isFalse);
    expect(cubit.state.issue, BasketIssue.storage);
    expect(repository.catalogue.windows.first.products.first.stock, 8);
    store.failWrites = false;
    expect(await cubit.place(), isTrue);
  });

  test(
    'reconciles a rejected price and keeps the confirmed amount visible',
    () async {
      final repository = DemoBasketRepository();
      final cubit = BasketCubit(repository, MemoryBasketStore());
      addTearDown(cubit.close);
      await cubit.start();
      final original = cubit.state.window!;
      final item = original.products.first;
      cubit.change(item, 1);
      repository.catalogue = Catalogue([
        (
          pickup: original.pickup,
          products: [
            Product(
              item.id,
              item.name,
              item.unit,
              item.image,
              9200,
              item.stock,
            ),
          ],
        ),
      ]);
      expect(await cubit.place(), isFalse);
      expect(cubit.state.pending, isFalse);
      expect(cubit.state.issue, BasketIssue.price);
      expect(cubit.state.total, 9200);
      expect(await cubit.place(), isTrue);
      expect(cubit.state.checkout.receipt!.total, 9200);
    },
  );

  test('encodes prices and intent headers and maps server conflicts', () async {
    final demo = DemoBasketRepository();
    final window = demo.catalogue.windows.first;
    final product = window.products.first;
    final intent = Intent.create(window.pickup, [
      OrderLine(product.id, product.name, 1, product.price),
    ]);
    final client = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response.bytes(
          utf8.encode(jsonEncode(demo.catalogue.toJson())),
          200,
        );
      }
      expect(request.url.path, '/store/orders');
      expect(request.headers['idempotency-key'], intent.key);
      expect(jsonDecode(request.body), intent.toRequest());
      return http.Response('{"code":"priceChanged"}', 409);
    });
    addTearDown(client.close);
    final repository = ApiBasketRepository(
      Uri.parse('https://example.test/store/'),
      client,
    );
    final loaded = await repository.fetch() as Success<Catalogue>;
    expect(loaded.value.windows.first.products.first.name.tr, 'Çeri domates');
    final rejected = await repository.submit(intent) as Failure<Receipt>;
    expect(rejected.issue, BasketIssue.price);
    expect(Intent.fromJson(intent.toJson()).toRequest(), intent.toRequest());
    expect(
      () => Catalogue.fromJson({'currency': 'USD'}),
      throwsFormatException,
    );
  });
}

class _LostResponseRepository implements BasketRepository {
  final _demo = DemoBasketRepository();
  final sentKeys = <String>[];
  Receipt? receipt;

  @override
  bool get demo => false;

  @override
  Future<Result<Catalogue>> fetch() => _demo.fetch();

  @override
  Future<Result<Receipt>> submit(Intent intent) async {
    sentKeys.add(intent.key);
    final result = await _demo.submit(intent);
    if (sentKeys.length == 1 && result is Success<Receipt>) {
      receipt = result.value;
      return const Failure(BasketIssue.unavailable);
    }
    return result;
  }
}
