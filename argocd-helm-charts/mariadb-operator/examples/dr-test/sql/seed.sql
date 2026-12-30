-- Replace __ROWS__ with the row count before you run this file.

SET SESSION sql_mode = 'STRICT_ALL_TABLES';
SET SESSION time_zone = '+00:00';
SET SESSION foreign_key_checks = 0;

USE drtest_main;
DROP VIEW IF EXISTS v_customer_totals;
DROP TABLE IF EXISTS heartbeat, orders, accounts, customers;
DROP PROCEDURE IF EXISTS transfer;
DROP FUNCTION IF EXISTS fn_vat;
DROP EVENT IF EXISTS ev_drtest_noop;

CREATE TABLE customers (
  id            INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  email         VARCHAR(191) NOT NULL,
  full_name     VARCHAR(255) NOT NULL,
  country       CHAR(2)      NOT NULL,
  status        ENUM('new','active','blocked') NOT NULL,
  flags         BIT(8)       NOT NULL,
  balance       DECIMAL(12,2) NOT NULL,
  score         DOUBLE       NULL,
  birth_date    DATE         NULL,
  created_at    DATETIME(6)  NOT NULL,
  notes         TEXT         NULL,
  avatar        BLOB         NULL,
  profile       JSON         NULL,
  order_count   INT UNSIGNED NOT NULL DEFAULT 0,
  name_len      SMALLINT AS (CHAR_LENGTH(full_name)) VIRTUAL,
  UNIQUE KEY uq_email (email),
  KEY ix_country_status (country, status),
  KEY ix_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO customers (id, email, full_name, country, status, flags, balance, score, birth_date, created_at, notes, avatar, profile)
SELECT seq,
       CONCAT('user', seq, '@example.test'),
       CONCAT(ELT(1 + seq % 5, 'Kåre Ølsen', 'Björk Þórsdóttir', 'Søren Æbelø', 'Zoë 🚀 Müller', 'Łukasz Ñúñez'), ' #', seq),
       ELT(1 + seq % 6, 'DK', 'SE', 'NO', 'FI', 'IS', 'NL'),
       ELT(1 + seq % 3, 'new', 'active', 'blocked'),
       seq % 256,
       ROUND((seq % 100000) / 7, 2),
       IF(seq % 11 = 0, NULL, seq / 3.0e0 + 0.1e0),
       IF(seq % 10 = 0, NULL, DATE_ADD('1960-01-01', INTERVAL seq % 18000 DAY)),
       DATE_ADD('2020-01-01 00:00:00', INTERVAL seq SECOND) + INTERVAL (seq * 37) % 1000000 MICROSECOND,
       IF(seq % 4 = 0, NULL, REPEAT(CONCAT('note ', seq, ' "quoted" \'single\' back\\slash tab\t nl\n '), 1 + seq % 4)),
       IF(seq % 5 = 0, NULL, CONCAT(UNHEX(MD5(seq)), X'00FF00', UNHEX(SHA1(seq)))),
       IF(seq % 7 = 0, NULL, JSON_OBJECT('seq', seq, 'tags', JSON_ARRAY('a', seq % 5, 'ø'), 'vip', seq % 13 = 0))
FROM seq_1_to___ROWS__;

-- The dump must keep AUTO_INCREMENT, not only MAX(id)+1.
ALTER TABLE customers AUTO_INCREMENT = 10000000;

CREATE TABLE orders (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  customer_id INT UNSIGNED NOT NULL,
  ref         VARCHAR(32)  NOT NULL,
  amount      DECIMAL(12,2) NOT NULL,
  currency    CHAR(3)      NOT NULL,
  ordered_at  DATETIME(6)  NOT NULL,
  source      VARCHAR(16)  NOT NULL DEFAULT 'seed',
  UNIQUE KEY uq_ref (ref),
  KEY ix_customer (customer_id, ordered_at),
  CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES customers (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO orders (customer_id, ref, amount, currency, ordered_at)
SELECT 1 + (seq % __ROWS__), CONCAT('OR', LPAD(seq, 12, '0')), ROUND((seq % 50000) / 3, 2),
       ELT(1 + seq % 4, 'DKK', 'SEK', 'NOK', 'EUR'),
       DATE_ADD('2021-06-01 00:00:00', INTERVAL seq * 2 SECOND) + INTERVAL (seq * 91) % 1000000 MICROSECOND
FROM seq_1_to___ROWS__;
INSERT INTO orders (customer_id, ref, amount, currency, ordered_at)
SELECT 1 + ((seq * 7) % __ROWS__), CONCAT('OX', LPAD(seq, 12, '0')), ROUND((seq % 9000) / 9, 2), 'EUR',
       DATE_ADD('2023-01-01 00:00:00', INTERVAL seq SECOND)
FROM seq_1_to___ROWS__;

UPDATE customers c JOIN (SELECT customer_id, COUNT(*) n FROM orders GROUP BY customer_id) o ON o.customer_id = c.id
SET c.order_count = o.n;

-- Ledger: transfer() moves money in one transaction, so SUM(balance) is 1000000.00 in every consistent snapshot.
CREATE TABLE accounts (
  id      INT UNSIGNED NOT NULL PRIMARY KEY,
  balance DECIMAL(14,2) NOT NULL,
  version BIGINT UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO accounts (id, balance) SELECT seq, 1000.00 FROM seq_1_to_1000;

CREATE TABLE heartbeat (
  id     BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  ts     DATETIME(6) NOT NULL,
  writer VARCHAR(64) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE VIEW v_customer_totals AS
  SELECT c.country, COUNT(*) AS customers, SUM(c.balance) AS balance, SUM(c.order_count) AS orders
  FROM customers c GROUP BY c.country;

DELIMITER //
CREATE PROCEDURE transfer(IN p_from INT UNSIGNED, IN p_to INT UNSIGNED, IN p_amount DECIMAL(14,2))
  MODIFIES SQL DATA
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
  START TRANSACTION;
  UPDATE accounts SET balance = balance - p_amount, version = version + 1 WHERE id = p_from;
  UPDATE accounts SET balance = balance + p_amount, version = version + 1 WHERE id = p_to;
  COMMIT;
END//
CREATE FUNCTION fn_vat(p_amount DECIMAL(12,2)) RETURNS DECIMAL(12,2) DETERMINISTIC
  RETURN ROUND(p_amount * 1.25, 2)//
CREATE TRIGGER trg_orders_source BEFORE INSERT ON orders FOR EACH ROW
BEGIN
  IF NEW.source = '' THEN SET NEW.source = 'trigger'; END IF;
END//
DELIMITER ;

-- Disabled: only the definition is under test.
CREATE EVENT ev_drtest_noop ON SCHEDULE EVERY 1 DAY STARTS '2030-01-01 00:00:00' DISABLE
  DO DELETE FROM heartbeat WHERE ts < '2000-01-01';

USE drtest_feed;
DROP TABLE IF EXISTS feed_items, import_runs;

CREATE TABLE import_runs (
  id          INT UNSIGNED NOT NULL PRIMARY KEY,
  started_at  DATETIME(6) NOT NULL,
  finished_at DATETIME(6) NULL,
  status      ENUM('running','ok','failed') NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO import_runs
SELECT seq, DATE_ADD('2024-01-01', INTERVAL seq HOUR),
       IF(seq % 50 = 0, NULL, DATE_ADD('2024-01-01', INTERVAL seq * 60 + 45 MINUTE)),
       IF(seq % 50 = 0, 'running', IF(seq % 17 = 0, 'failed', 'ok'))
FROM seq_1_to_5000;

CREATE TABLE feed_items (
  id       BIGINT UNSIGNED NOT NULL PRIMARY KEY,
  run_id   INT UNSIGNED NOT NULL,
  sku      VARCHAR(64) NOT NULL,
  payload  LONGTEXT NOT NULL,
  checksum BINARY(20) NOT NULL,
  KEY ix_run (run_id),
  KEY ix_sku (sku),
  CONSTRAINT fk_items_run FOREIGN KEY (run_id) REFERENCES import_runs (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO feed_items
SELECT seq, 1 + seq % 5000, CONCAT('SKU-', seq % 99991),
       CONCAT('{"seq":', seq, ',"title":"Item ünïcødé ✓ ', seq, '","body":"', REPEAT('lorem ipsum ', 1 + seq % 60), '"}'),
       UNHEX(SHA1(CONCAT('item', seq)))
FROM seq_1_to___ROWS__
WHERE seq % 2 = 0;

USE drtest_sales;
DROP TABLE IF EXISTS deal_lines, deals;

CREATE TABLE deals (
  deal_id    INT UNSIGNED NOT NULL,
  market     CHAR(2) NOT NULL,
  title      VARCHAR(255) NOT NULL,
  valid_from DATE NOT NULL,
  valid_to   DATE NULL,
  price      DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (deal_id, market)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO deals
SELECT seq DIV 6, ELT(1 + seq % 6, 'DK', 'SE', 'NO', 'FI', 'IS', 'NL'),
       CONCAT('Offer ', seq DIV 6, ' – ', ELT(1 + seq % 3, 'ÆØÅ', 'ÄÖÜ', 'ÑÇß')),
       DATE_ADD('2025-01-01', INTERVAL seq % 365 DAY),
       IF(seq % 9 = 0, NULL, DATE_ADD('2026-01-01', INTERVAL seq % 365 DAY)),
       ROUND(99 + (seq % 5000) / 3, 2)
FROM seq_0_to_59999;

CREATE TABLE deal_lines (
  deal_id INT UNSIGNED NOT NULL,
  market  CHAR(2) NOT NULL,
  line_no SMALLINT UNSIGNED NOT NULL,
  text    VARCHAR(500) NOT NULL,
  PRIMARY KEY (deal_id, market, line_no),
  CONSTRAINT fk_lines_deal FOREIGN KEY (deal_id, market) REFERENCES deals (deal_id, market) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO deal_lines
SELECT d.deal_id, d.market, s.seq, CONCAT('line ', s.seq, ' of ', d.title)
FROM deals d JOIN seq_1_to_3 s;

USE drtest_catalog;
DROP TABLE IF EXISTS products, legacy_aria;

CREATE TABLE products (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  code       VARCHAR(32) NOT NULL UNIQUE,
  name       VARCHAR(255) NOT NULL,
  weight_kg  FLOAT NULL,
  updated_at TIMESTAMP(3) NOT NULL DEFAULT '2025-01-01 00:00:00.000'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO products (id, code, name, weight_kg, updated_at)
SELECT seq, CONCAT('P', LPAD(seq, 8, '0')), CONCAT('Product ', seq, ' — ', ELT(1 + seq % 2, 'blå', 'grøn')),
       IF(seq % 6 = 0, NULL, (seq % 400) / 8), FROM_UNIXTIME(1735689600 + seq, '%Y-%m-%d %H:%i:%s.%f')
FROM seq_1_to_50000;

-- Not transactional: --single-transaction gives it no consistent snapshot. It is static, so it must still match.
CREATE TABLE legacy_aria (
  id  INT UNSIGNED NOT NULL PRIMARY KEY,
  val VARCHAR(64) NOT NULL
) ENGINE=Aria DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
INSERT INTO legacy_aria SELECT seq, CONCAT('aria-', seq) FROM seq_1_to_10000;

SET SESSION foreign_key_checks = 1;
