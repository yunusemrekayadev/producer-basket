CREATE TABLE pickup_windows (
  id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  name_en VARCHAR(80) NOT NULL,
  name_tr VARCHAR(80) NOT NULL,
  pickup_date DATE NOT NULL,
  slot VARCHAR(24) NOT NULL,
  order_until DATETIME NOT NULL,
  enabled BOOLEAN NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE products (
  id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  name_en VARCHAR(80) NOT NULL,
  name_tr VARCHAR(80) NOT NULL,
  unit_en VARCHAR(40) NOT NULL,
  unit_tr VARCHAR(40) NOT NULL,
  image_key VARCHAR(20) NOT NULL,
  position SMALLINT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE inventory (
  pickup_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  product_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  price_minor INT UNSIGNED NOT NULL CHECK (price_minor BETWEEN 1 AND 10000000),
  stock INT UNSIGNED NOT NULL,
  PRIMARY KEY (pickup_id, product_id),
  FOREIGN KEY (pickup_id) REFERENCES pickup_windows(id),
  FOREIGN KEY (product_id) REFERENCES products(id)
) ENGINE=InnoDB;

CREATE TABLE orders (
  id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
  intent_hash BINARY(32) NOT NULL UNIQUE,
  request_hash BINARY(32) NOT NULL,
  pickup_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  pickup_name_en VARCHAR(80) NOT NULL,
  pickup_name_tr VARCHAR(80) NOT NULL,
  pickup_date DATE NOT NULL,
  pickup_slot VARCHAR(24) NOT NULL,
  total_minor INT UNSIGNED NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (pickup_id) REFERENCES pickup_windows(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE order_lines (
  order_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  product_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  quantity TINYINT UNSIGNED NOT NULL CHECK (quantity BETWEEN 1 AND 10),
  price_minor INT UNSIGNED NOT NULL CHECK (price_minor BETWEEN 1 AND 10000000),
  name_en VARCHAR(80) NOT NULL,
  name_tr VARCHAR(80) NOT NULL,
  PRIMARY KEY (order_id, product_id),
  FOREIGN KEY (order_id) REFERENCES orders(id),
  FOREIGN KEY (product_id) REFERENCES products(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
