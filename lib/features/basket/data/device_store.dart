import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/basket.dart';
import '../domain/basket_repository.dart';

class DeviceBasketStore implements BasketStore {
  DeviceBasketStore(this._scope);

  final String _scope;
  final _settings = SharedPreferencesAsync();
  static const _vault = FlutterSecureStorage();
  String get _cache => 'basket.catalogue:$_scope';
  String get _checkout => 'basket.checkout:$_scope';

  @override
  Future<Catalogue?> cached() async {
    final value = await _settings.getString(_cache);
    return value == null
        ? null
        : Catalogue.fromJson(asObject(jsonDecode(value)));
  }

  @override
  Future<void> cache(Catalogue data) =>
      _settings.setString(_cache, jsonEncode(data.toJson()));

  @override
  Future<Checkout> checkout() async {
    final value = await _vault.read(key: _checkout);
    if (value == null) return (intent: null, receipt: null);
    final map = asObject(jsonDecode(value));
    return (
      intent: map['intent'] == null
          ? null
          : Intent.fromJson(asObject(map['intent'])),
      receipt: map['receipt'] == null
          ? null
          : Receipt.fromJson(asObject(map['receipt'])),
    );
  }

  @override
  Future<void> saveCheckout(Checkout value) => _vault.write(
    key: _checkout,
    value: jsonEncode({
      'intent': value.intent?.toJson(),
      'receipt': value.receipt?.toJson(),
    }),
  );
}
