import 'dart:math';

typedef Names = ({String en, String tr});

String localized(Names value, String language) =>
    language == 'tr' ? value.tr : value.en;

Map<String, Object?> asObject(Object? value) {
  if (value is Map<String, Object?>) return value;
  throw const FormatException('Expected object');
}

List<Object?> asList(Object? value) {
  if (value is List<Object?>) return value;
  throw const FormatException('Expected list');
}

String string(Map<String, Object?> value, String key) {
  if (value[key] case final String field) return field;
  throw const FormatException('Expected text field');
}

int nonnegative(Map<String, Object?> value, String key) {
  if (value[key] case final int field when field >= 0) return field;
  throw const FormatException('Expected nonnegative integer');
}

Names names(Object? value) {
  final map = asObject(value);
  return (en: string(map, 'en'), tr: string(map, 'tr'));
}

Map<String, String> nameJson(Names name) => {'en': name.en, 'tr': name.tr};

class Pickup {
  const Pickup(this.id, this.name, this.date, this.slot);

  factory Pickup.fromJson(Map<String, Object?> map) => Pickup(
    string(map, 'id'),
    names(map['name']),
    string(map, 'date'),
    string(map, 'slot'),
  );

  final String id;
  final Names name;
  final String date;
  final String slot;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': nameJson(name),
    'date': date,
    'slot': slot,
  };
}

class Product {
  const Product(
    this.id,
    this.name,
    this.unit,
    this.image,
    this.price,
    this.stock,
  );

  factory Product.fromJson(Map<String, Object?> map) => Product(
    string(map, 'id'),
    names(map['name']),
    names(map['unit']),
    string(map, 'image'),
    nonnegative(map, 'priceMinor'),
    nonnegative(map, 'available'),
  );

  final String id;
  final Names name;
  final Names unit;
  final String image;
  final int price;
  final int stock;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': nameJson(name),
    'unit': nameJson(unit),
    'image': image,
    'priceMinor': price,
    'available': stock,
  };
}

class Catalogue {
  const Catalogue(this.windows);

  factory Catalogue.fromJson(Map<String, Object?> map) {
    if (map['currency'] != 'TRY') {
      throw const FormatException('Unsupported currency');
    }
    return Catalogue(
      asList(map['windows']).map((value) {
        final window = asObject(value);
        return (
          pickup: Pickup.fromJson(window),
          products: asList(window['products'])
              .map((entry) => Product.fromJson(asObject(entry)))
              .toList(),
        );
      }).toList(),
    );
  }

  final List<({Pickup pickup, List<Product> products})> windows;

  Map<String, Object?> toJson() => {
    'currency': 'TRY',
    'windows': windows
        .map(
          (window) => {
            ...window.pickup.toJson(),
            'products': window.products.map((item) => item.toJson()).toList(),
          },
        )
        .toList(),
  };
}

class OrderLine {
  const OrderLine(this.product, this.name, this.quantity, this.price);

  factory OrderLine.fromJson(Map<String, Object?> map) => OrderLine(
    string(map, 'product'),
    names(map['name']),
    nonnegative(map, 'quantity'),
    nonnegative(map, 'priceMinor'),
  );

  final String product;
  final Names name;
  final int quantity;
  final int price;

  Map<String, Object?> toJson() => {
    'product': product,
    'name': nameJson(name),
    'quantity': quantity,
    'priceMinor': price,
  };
}

class Intent {
  const Intent(this.key, this.pickup, this.lines);

  factory Intent.create(Pickup pickup, List<OrderLine> lines) {
    final random = Random.secure();
    final key = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return Intent(key, pickup, lines);
  }

  factory Intent.fromJson(Map<String, Object?> map) => Intent(
    string(map, 'key'),
    Pickup.fromJson(asObject(map['pickup'])),
    asList(map['items'])
        .map((entry) => OrderLine.fromJson(asObject(entry)))
        .toList(),
  );

  final String key;
  final Pickup pickup;
  final List<OrderLine> lines;

  Map<String, Object?> toJson() => {
    'key': key,
    'pickup': pickup.toJson(),
    'items': lines.map((line) => line.toJson()).toList(),
  };

  Map<String, Object?> toRequest() => {
    'pickup': pickup.id,
    'items': lines
        .map(
          (line) => {
            'product': line.product,
            'quantity': line.quantity,
            'priceMinor': line.price,
          },
        )
        .toList(),
  };
}

class Receipt {
  const Receipt(this.code, this.pickup, this.lines, this.total);

  factory Receipt.fromJson(Map<String, Object?> map) {
    if (map['currency'] != 'TRY') {
      throw const FormatException('Unsupported currency');
    }
    return Receipt(
      string(map, 'code'),
      Pickup.fromJson(asObject(map['pickup'])),
      asList(map['items'])
          .map((entry) => OrderLine.fromJson(asObject(entry)))
          .toList(),
      nonnegative(map, 'totalMinor'),
    );
  }

  final String code;
  final Pickup pickup;
  final List<OrderLine> lines;
  final int total;

  Map<String, Object?> toJson() => {
    'currency': 'TRY',
    'code': code,
    'pickup': pickup.toJson(),
    'totalMinor': total,
    'items': lines.map((line) => line.toJson()).toList(),
  };
}

enum BasketIssue { unavailable, stock, price, closed, invalid, intent, storage }

sealed class Result<T> {
  const Result();
}

final class Success<T> extends Result<T> {
  const Success(this.value);
  final T value;
}

final class Failure<T> extends Result<T> {
  const Failure(this.issue);
  final BasketIssue issue;
}
