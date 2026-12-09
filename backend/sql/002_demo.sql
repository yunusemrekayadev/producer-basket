SET NAMES utf8mb4;

-- This fixture runs only when a fresh local Docker volume is initialized.
SET @saturday = DATE_ADD(UTC_DATE(), INTERVAL (1 + MOD(11 - WEEKDAY(UTC_DATE()), 7)) DAY);
INSERT INTO pickup_windows (id, name_en, name_tr, pickup_date, slot, order_until) VALUES
('harbor', 'Harbor market', 'Liman pazarı', @saturday, '10:00–12:00', TIMESTAMP(@saturday, '06:00:00')),
('park', 'Park pavilion', 'Park pavyonu', @saturday, '13:00–15:00', TIMESTAMP(@saturday, '09:00:00'));

INSERT INTO products VALUES
('tomatoes', 'Cherry tomatoes', 'Çeri domates', '500 g punnet', '500 g paket', 'tomatoes', 1),
('bread', 'Country sourdough', 'Köy ekşi mayalı ekmeği', '680 g loaf', '680 g somun', 'bread', 2),
('honey', 'Wildflower honey', 'Çiçek balı', '250 g jar', '250 g kavanoz', 'honey', 3),
('carrots', 'Rainbow carrots', 'Renkli havuçlar', '400 g bunch', '400 g demet', 'carrots', 4);

INSERT INTO inventory VALUES
('harbor', 'tomatoes', 8500, 8), ('harbor', 'bread', 12500, 6),
('harbor', 'honey', 17900, 4), ('harbor', 'carrots', 6900, 3),
('park', 'tomatoes', 8500, 4), ('park', 'bread', 12500, 8),
('park', 'honey', 17900, 2), ('park', 'carrots', 6900, 0);
