-- Schéma PostgreSQL : StockShop
-- Note : le type correct est TIMESTAMPTZ (le PDF source contenait "TIMESTAMPZ",
-- coquille corrigée ici pour que le schéma s'exécute réellement sur PostgreSQL).
DROP TABLE IF EXISTS stock_movements, sale_items, sales, products, suppliers, categories, users
CASCADE;

CREATE TABLE users (
  id SERIAL PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(150) NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  role VARCHAR(20) NOT NULL CHECK (role IN ('admin','manager','vendeur')),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE categories (
  id SERIAL PRIMARY KEY,
  name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE suppliers (
  id SERIAL PRIMARY KEY,
  name VARCHAR(150) NOT NULL,
  phone VARCHAR(30),
  email VARCHAR(150),
  address TEXT
);

CREATE TABLE products (
  id SERIAL PRIMARY KEY,
  name VARCHAR(150) NOT NULL,
  barcode VARCHAR(64) UNIQUE,
  category_id INT REFERENCES categories(id) ON DELETE SET NULL,
  supplier_id INT REFERENCES suppliers(id) ON DELETE SET NULL,
  cost_price NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (cost_price >= 0),
  price NUMERIC(12,2) NOT NULL CHECK (price >= 0),
  stock INT NOT NULL DEFAULT 0 CHECK (stock >= 0),
  min_stock INT NOT NULL DEFAULT 5 CHECK (min_stock >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expiry_date DATE product_expiry_date CHECK (expiry_date IS NULL OR expiry_date > NOW()::DATE)
);

CREATE INDEX idx_products_name ON products (LOWER(name));

CREATE TABLE sales (
  id SERIAL PRIMARY KEY,
  user_id INT NOT NULL REFERENCES users(id),
  customer_name VARCHAR(120),
  total NUMERIC(12,2) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_sales_date ON sales (created_at);

CREATE TABLE sale_items (
  id SERIAL PRIMARY KEY,
  sale_id INT NOT NULL REFERENCES sales(id) ON DELETE CASCADE,
  product_id INT NOT NULL REFERENCES products(id),
  quantity INT NOT NULL CHECK (quantity > 0),
  unit_price NUMERIC(12,2) NOT NULL
);

CREATE TABLE stock_movements (
  id SERIAL PRIMARY KEY,
  product_id INT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  user_id INT REFERENCES users(id),
  type VARCHAR(10) NOT NULL CHECK (type IN ('in','out','adjust')),
  quantity INT NOT NULL,
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);