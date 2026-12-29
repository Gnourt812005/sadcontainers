CREATE DATABASE inventory;
USE inventory;
CREATE TABLE items (
  sku VARCHAR(16) PRIMARY KEY,
  name VARCHAR(64) NOT NULL,
  quantity INT NOT NULL
);
CREATE TABLE adjustments (
  id INT AUTO_INCREMENT PRIMARY KEY,
  sku VARCHAR(16) NOT NULL,
  delta INT NOT NULL,
  note VARCHAR(120) NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (sku) REFERENCES items (sku)
);
INSERT INTO items VALUES
  ('BRK-204', 'Brake pad set', 40),
  ('FLT-118', 'Oil filter', 125),
  ('GSK-077', 'Head gasket', 12),
  ('HSE-310', 'Radiator hose', 33),
  ('SPK-002', 'Spark plug', 300),
  ('WPR-451', 'Wiper blade', 58);
INSERT INTO adjustments (sku, delta, note) VALUES
  ('FLT-118', -5, 'workshop pickup'),
  ('SPK-002', 100, 'supplier delivery');
CREATE USER 'inventory_app'@'%' IDENTIFIED BY 'shelf-7c41';
GRANT SELECT ON inventory.* TO 'inventory_app'@'%';
DELETE FROM mysql.global_priv WHERE User='';
FLUSH PRIVILEGES;
