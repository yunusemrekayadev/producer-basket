import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/basket.dart';
import '../domain/basket_repository.dart';

class ApiBasketRepository implements BasketRepository {
  ApiBasketRepository(this._endpoint, this._client);
  final Uri _endpoint;
  final http.Client _client;

  @override
  bool get demo => false;

  @override
  Future<Result<Catalogue>> fetch() =>
      _request('GET', 'catalogue', Catalogue.fromJson);

  @override
  Future<Result<Receipt>> submit(Intent intent) =>
      _request('POST', 'orders', Receipt.fromJson, intent: intent);

  Future<Result<T>> _request<T>(
    String method,
    String path,
    T Function(Map<String, Object?>) decode, {
    Intent? intent,
  }) async {
    try {
      final request = http.Request(method, _endpoint.resolve(path))
        ..followRedirects = false;
      if (intent != null) {
        request.headers.addAll({
          'Content-Type': 'application/json',
          'Idempotency-Key': intent.key,
        });
        request.body = jsonEncode(intent.toRequest());
      }
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200 || response.statusCode == 201) {
        return Success(
          decode(asObject(jsonDecode(utf8.decode(response.bodyBytes)))),
        );
      }
      if ({400, 409, 413, 415}.contains(response.statusCode)) {
        final code = asObject(
          jsonDecode(utf8.decode(response.bodyBytes)),
        )['code'];
        return Failure(switch (code) {
          'soldOut' => BasketIssue.stock,
          'priceChanged' => BasketIssue.price,
          'closed' => BasketIssue.closed,
          'intentMismatch' => BasketIssue.intent,
          'invalid' => BasketIssue.invalid,
          _ => BasketIssue.unavailable,
        });
      }
      return const Failure(BasketIssue.unavailable);
    } on Exception {
      // A missing or unreadable response does not tell us whether MySQL committed.
      return const Failure(BasketIssue.unavailable);
    }
  }
}

class DemoBasketRepository implements BasketRepository {
  static const _products = [
    Product(
      'tomatoes',
      (en: 'Cherry tomatoes', tr: 'Çeri domates'),
      (en: '500 g punnet', tr: '500 g paket'),
      'tomatoes',
      8500,
      8,
    ),
    Product(
      'bread',
      (en: 'Country sourdough', tr: 'Köy ekşi mayalı ekmeği'),
      (en: '680 g loaf', tr: '680 g somun'),
      'bread',
      12500,
      6,
    ),
    Product(
      'honey',
      (en: 'Wildflower honey', tr: 'Çiçek balı'),
      (en: '250 g jar', tr: '250 g kavanoz'),
      'honey',
      17900,
      4,
    ),
    Product(
      'carrots',
      (en: 'Rainbow carrots', tr: 'Renkli havuçlar'),
      (en: '400 g bunch', tr: '400 g demet'),
      'carrots',
      6900,
      3,
    ),
  ];

  DemoBasketRepository() {
    final today = DateTime.now();
    final untilSaturday = 1 + (12 - today.weekday) % 7;
    final date = DateTime(
      today.year,
      today.month,
      today.day + untilSaturday,
    ).toIso8601String().substring(0, 10);
    catalogue = Catalogue([
      (
        pickup: Pickup(
          'harbor',
          (en: 'Harbor market', tr: 'Liman pazarı'),
          date,
          '10:00–12:00',
        ),
        products: [..._products],
      ),
      (
        pickup: Pickup(
          'park',
          (en: 'Park pavilion', tr: 'Park pavyonu'),
          date,
          '13:00–15:00',
        ),
        products: [
          for (final item in _products)
            Product(
              item.id,
              item.name,
              item.unit,
              item.image,
              item.price,
              item.id == 'carrots' ? 0 : item.stock,
            ),
        ],
      ),
    ]);
  }

  late Catalogue catalogue;
  bool online = true;
  final _orders = <String, ({String fingerprint, Receipt receipt})>{};

  @override
  bool get demo => true;

  @override
  Future<Result<Catalogue>> fetch() async =>
      online ? Success(catalogue) : const Failure(BasketIssue.unavailable);

  @override
  Future<Result<Receipt>> submit(Intent intent) async {
    if (!online) return const Failure(BasketIssue.unavailable);
    final payload = jsonEncode(intent.toRequest());
    final existing = _orders[intent.key];
    if (existing != null) {
      return existing.fingerprint == payload
          ? Success(existing.receipt)
          : const Failure(BasketIssue.intent);
    }
    final index = catalogue.windows.indexWhere(
      (window) => window.pickup.id == intent.pickup.id,
    );
    if (index < 0) return const Failure(BasketIssue.closed);
    final window = catalogue.windows[index];
    final requested = {for (final row in intent.lines) row.product: row};
    if (requested.length != intent.lines.length || requested.isEmpty) {
      return const Failure(BasketIssue.invalid);
    }
    for (final row in intent.lines) {
      final product = window.products
          .where((item) => item.id == row.product)
          .firstOrNull;
      if (row.quantity < 1 || row.quantity > 10) {
        return const Failure(BasketIssue.invalid);
      }
      if (product == null || product.stock < row.quantity) {
        return const Failure(BasketIssue.stock);
      }
      if (row.price != product.price) return const Failure(BasketIssue.price);
    }
    final products = [
      for (final product in window.products)
        Product(
          product.id,
          product.name,
          product.unit,
          product.image,
          product.price,
          product.stock - (requested[product.id]?.quantity ?? 0),
        ),
    ];
    final windows = [...catalogue.windows];
    windows[index] = (pickup: window.pickup, products: products);
    catalogue = Catalogue(windows);
    final total = intent.lines.fold(
      0,
      (sum, line) => sum + line.price * line.quantity,
    );
    final receipt = Receipt(
      intent.key.substring(0, 12),
      intent.pickup,
      intent.lines,
      total,
    );
    _orders[intent.key] = (fingerprint: payload, receipt: receipt);
    return Success(receipt);
  }
}
