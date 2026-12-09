import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;

import '../features/basket/data/device_store.dart';
import '../features/basket/data/repositories.dart';
import '../features/basket/domain/basket_repository.dart';
import 'preferences.dart';

GetIt basketServices(
  BasketRepository repository,
  BasketStore store,
  Preferences preferences,
) => GetIt.asNewInstance()
  ..registerSingleton<BasketRepository>(repository)
  ..registerSingleton<BasketStore>(store)
  ..registerSingleton<Preferences>(preferences);

GetIt bootstrapBasket(Preferences preferences) {
  const mode = String.fromEnvironment('BASKET_BACKEND', defaultValue: 'demo');
  const url = String.fromEnvironment('BASKET_API_URL');
  if (mode == 'demo') {
    return basketServices(
      DemoBasketRepository(),
      DeviceBasketStore('demo'),
      preferences,
    );
  }
  final endpoint = Uri.tryParse(url.endsWith('/') ? url : '$url/');
  if (mode != 'mysql' ||
      endpoint == null ||
      endpoint.host.isEmpty ||
      endpoint.userInfo.isNotEmpty ||
      endpoint.hasQuery ||
      endpoint.hasFragment ||
      (endpoint.scheme != 'https' &&
          !(kDebugMode &&
              endpoint.scheme == 'http' &&
              const {
                '10.0.2.2',
                '127.0.0.1',
                'localhost',
              }.contains(endpoint.host)))) {
    throw const FormatException('Invalid Producer Basket endpoint');
  }
  final client = http.Client();
  return basketServices(
    ApiBasketRepository(endpoint, client),
    DeviceBasketStore(endpoint.toString()),
    preferences,
  )..registerSingleton<http.Client>(
    client,
    dispose: (client) => client.close(),
  );
}
