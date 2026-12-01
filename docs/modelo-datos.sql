-- =====================================================================
-- ecom.iamet.mx · Modelo de datos base (PostgreSQL 17 + pgvector)
-- Versión 1.0 · 30/11/2026
-- Se aplica sobre la base ecom_iamet del contenedor global_postgres_db.
-- =====================================================================

CREATE SCHEMA IF NOT EXISTS ecom;
SET search_path = ecom, public;

CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS unaccent;

-- ---------------------------------------------------------------------
-- Tipos
-- ---------------------------------------------------------------------
CREATE TYPE user_role AS ENUM ('superadmin','catalogo','comercial','credito_cobranza','marketing','soporte','cliente_b2b','cliente_b2c');
CREATE TYPE sync_status AS ENUM ('queued','running','success','partial','failed');
CREATE TYPE order_status AS ENUM ('draft','pending_payment','paid','partially_paid','invoiced','fulfilled','closed','cancelled','refunded');
CREATE TYPE payment_method AS ENUM ('points','credit','card','spei','oxxo','msi','transfer','manual');
CREATE TYPE payment_status AS ENUM ('pending','authorized','paid','failed','refunded','cancelled');
CREATE TYPE invoice_type AS ENUM ('PUE','PPD');
CREATE TYPE cfdi_status AS ENUM ('draft','stamped','cancelled','error');
CREATE TYPE points_entry_type AS ENUM ('earn','redeem','reverse','expire','adjust');
CREATE TYPE credit_status AS ENUM ('sin_solicitud','en_revision','aprobado','suspendido','bloqueado','cancelado');
CREATE TYPE kyc_status AS ENUM ('pendiente','en_revision','aprobado','rechazado');
CREATE TYPE credit_movement_type AS ENUM ('charge','payment','reserve','release','adjustment','writeoff');
CREATE TYPE ai_role AS ENUM ('system','user','assistant','tool');
CREATE TYPE delivery_status AS ENUM ('pending','allocated','picking','packed','shipped','in_transit','delivered','failed','returned','cancelled');
CREATE TYPE delivery_method AS ENUM ('parcel','freight','pickup','digital');
CREATE TYPE quote_status AS ENUM ('draft','sent','accepted','rejected','expired','converted','cancelled');
CREATE TYPE report_format AS ENUM ('csv','xlsx','pdf');
CREATE TYPE po_status AS ENUM ('draft','sent','confirmed','partially_shipped','shipped','received','cancelled','rejected');

-- ---------------------------------------------------------------------
-- Utilidades
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ---------------------------------------------------------------------
-- Catálogo
-- ---------------------------------------------------------------------
CREATE TABLE distributors (
  id                bigserial PRIMARY KEY,
  name              text NOT NULL,
  code              text NOT NULL UNIQUE,
  feed_type         text NOT NULL CHECK (feed_type IN ('api','csv','xlsx','xml','manual')),
  api_base_url      text,
  credentials_ref   text,                      -- referencia a secreto, nunca la clave en claro
  default_margin    numeric(6,4) NOT NULL DEFAULT 0.25,
  priority          int NOT NULL DEFAULT 100,
  active            boolean NOT NULL DEFAULT true,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE distributor_feeds (
  id                bigserial PRIMARY KEY,
  distributor_id    bigint NOT NULL REFERENCES distributors(id),
  name              text NOT NULL,
  source_url        text,
  column_map        jsonb NOT NULL DEFAULT '{}'::jsonb,
  required_columns  text[] NOT NULL DEFAULT '{}',
  schedule_cron     text,
  last_run_at       timestamptz,
  active            boolean NOT NULL DEFAULT true,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE sync_runs (
  id                bigserial PRIMARY KEY,
  feed_id           bigint NOT NULL REFERENCES distributor_feeds(id),
  status            sync_status NOT NULL DEFAULT 'queued',
  rows_read         int NOT NULL DEFAULT 0,
  rows_created      int NOT NULL DEFAULT 0,
  rows_updated      int NOT NULL DEFAULT 0,
  rows_rejected     int NOT NULL DEFAULT 0,
  error_log         jsonb NOT NULL DEFAULT '[]'::jsonb,
  started_at        timestamptz NOT NULL DEFAULT now(),
  finished_at       timestamptz
);

CREATE TABLE brands (
  id                bigserial PRIMARY KEY,
  name              text NOT NULL,
  slug              text NOT NULL UNIQUE,
  logo_url          text
);

CREATE TABLE categories (
  id                bigserial PRIMARY KEY,
  parent_id         bigint REFERENCES categories(id),
  name              text NOT NULL,
  slug              text NOT NULL UNIQUE,
  path              text NOT NULL,             -- materialized path para árboles
  position          int NOT NULL DEFAULT 0,
  active            boolean NOT NULL DEFAULT true
);

CREATE TABLE products (
  id                bigserial PRIMARY KEY,
  sku               text NOT NULL UNIQUE,      -- SKU canónico IAMET
  brand_id          bigint REFERENCES brands(id),
  category_id       bigint REFERENCES categories(id),
  title             text NOT NULL,
  slug              text NOT NULL UNIQUE,
  description       text,
  specs             jsonb NOT NULL DEFAULT '{}'::jsonb,  -- cpu_family, ram_gb, storage_gb, screen_in, ...
  gtin              text,
  sat_product_key   text,                      -- c_ClaveProdServ
  sat_unit_key      text,                      -- c_ClaveUnidad
  warranty_months   int,
  condition         text NOT NULL DEFAULT 'nuevo',
  status            text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','archived')),
  search_vector     tsvector GENERATED ALWAYS AS (
                      to_tsvector('spanish', coalesce(title,'') || ' ' || coalesce(description,''))
                    ) STORED,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  deleted_at        timestamptz
);

CREATE TABLE product_offers (
  id                bigserial PRIMARY KEY,
  product_id        bigint NOT NULL REFERENCES products(id),
  distributor_id    bigint NOT NULL REFERENCES distributors(id),
  distributor_sku   text NOT NULL,
  cost              numeric(14,2) NOT NULL,
  currency          char(3) NOT NULL DEFAULT 'MXN',
  list_price        numeric(14,2) NOT NULL,
  stock             int NOT NULL DEFAULT 0,
  branch            text NOT NULL DEFAULT 'CDMX',
  lead_time_days    int,
  last_synced_at    timestamptz NOT NULL DEFAULT now(),
  active            boolean NOT NULL DEFAULT true,
  UNIQUE (distributor_id, distributor_sku, branch)
);

CREATE TABLE price_lists (
  id                bigserial PRIMARY KEY,
  name              text NOT NULL,
  kind              text NOT NULL CHECK (kind IN ('public','b2b','volume','promo')),
  currency          char(3) NOT NULL DEFAULT 'MXN',
  active            boolean NOT NULL DEFAULT true
);

CREATE TABLE price_list_items (
  id                bigserial PRIMARY KEY,
  price_list_id     bigint NOT NULL REFERENCES price_lists(id) ON DELETE CASCADE,
  product_id        bigint NOT NULL REFERENCES products(id),
  min_qty           int NOT NULL DEFAULT 1,
  price             numeric(14,2) NOT NULL,
  valid_from        date,
  valid_to          date,
  UNIQUE (price_list_id, product_id, min_qty)
);

CREATE TABLE product_media (
  id                bigserial PRIMARY KEY,
  product_id        bigint NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  url               text NOT NULL,             -- URL pública en R2
  alt               text,
  position          int NOT NULL DEFAULT 0,
  kind              text NOT NULL DEFAULT 'image' CHECK (kind IN ('image','datasheet','video'))
);

CREATE TABLE product_relations (
  id                bigserial PRIMARY KEY,
  product_id        bigint NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  related_id        bigint NOT NULL REFERENCES products(id),
  relation          text NOT NULL CHECK (relation IN ('similar','accessory','compatible','upgrade')),
  weight            numeric(6,2) NOT NULL DEFAULT 1,
  UNIQUE (product_id, related_id, relation)
);

CREATE TABLE product_embeddings (
  product_id        bigint PRIMARY KEY REFERENCES products(id) ON DELETE CASCADE,
  model             text NOT NULL,
  embedding         vector(1536) NOT NULL,
  content_hash      text NOT NULL,
  updated_at        timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- Clientes
-- ---------------------------------------------------------------------
CREATE TABLE accounts (
  id                bigserial PRIMARY KEY,
  tenant_id         int NOT NULL DEFAULT 1,    -- reservado para multi-marca
  type              text NOT NULL CHECK (type IN ('b2c','b2b')),
  legal_name        text NOT NULL,
  trade_name        text,
  rfc               text,
  status            text NOT NULL DEFAULT 'active' CHECK (status IN ('pending','active','suspended','blocked')),
  price_list_id     bigint REFERENCES price_lists(id),
  credit_enabled    boolean NOT NULL DEFAULT false,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE users (
  id                bigserial PRIMARY KEY,
  account_id        bigint REFERENCES accounts(id),
  email             text NOT NULL UNIQUE,
  password_hash     text NOT NULL,             -- argon2id
  full_name         text NOT NULL,
  phone             text,
  role              user_role NOT NULL DEFAULT 'cliente_b2c',
  email_verified_at timestamptz,
  totp_secret       text,
  last_login_at     timestamptz,
  active            boolean NOT NULL DEFAULT true,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE addresses (
  id                bigserial PRIMARY KEY,
  account_id        bigint NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
  label             text,
  street            text NOT NULL,
  exterior          text,
  interior          text,
  neighborhood      text,
  city              text NOT NULL,
  state             text NOT NULL,
  postal_code       text NOT NULL,
  country           char(2) NOT NULL DEFAULT 'MX',
  is_default        boolean NOT NULL DEFAULT false
);

CREATE TABLE fiscal_profiles (
  id                bigserial PRIMARY KEY,
  account_id        bigint NOT NULL UNIQUE REFERENCES accounts(id) ON DELETE CASCADE,
  rfc               text NOT NULL,
  legal_name        text NOT NULL,
  tax_regime        text NOT NULL,             -- c_RegimenFiscal
  cfdi_use          text NOT NULL DEFAULT 'G03',
  postal_code       text NOT NULL,
  certificate_url   text,                      -- CSD/constancia en R2
  verified_at       timestamptz,
  updated_at        timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- Almacenes e inventario por almacén
-- ---------------------------------------------------------------------
CREATE TABLE warehouses (
  id                bigserial PRIMARY KEY,
  distributor_id    bigint NOT NULL REFERENCES distributors(id),
  code              text NOT NULL UNIQUE,      -- IAMET: TIJ-LEN, GDL-TEC, CDMX-SON ...
  external_code     text NOT NULL,             -- código del almacén en el sistema del distribuidor
  name              text NOT NULL,
  type              text NOT NULL DEFAULT 'sucursal' CHECK (type IN ('sucursal','cedis','bodega','virtual')),
  city              text NOT NULL,
  state             text NOT NULL,             -- c_Estado (CFDI)
  postal_code       text NOT NULL,
  street            text,
  phone             text,
  timezone          text NOT NULL DEFAULT 'America/Mexico_City',
  cutoff_time       time NOT NULL DEFAULT '14:00',  -- hora límite para surtir el mismo día
  priority          int NOT NULL DEFAULT 100,       -- menor = se intenta primero en la asignación
  lead_time_days    int NOT NULL DEFAULT 1,         -- días que tarda el distribuidor en surtir
  supports_pickup   boolean NOT NULL DEFAULT false, -- el distribuidor permite recolección en mostrador
  is_pickup_point   boolean NOT NULL DEFAULT false, -- habilitado por IAMET para recolección
  active            boolean NOT NULL DEFAULT true,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (distributor_id, external_code)
);

CREATE TABLE stock_levels (
  id                bigserial PRIMARY KEY,
  warehouse_id      bigint NOT NULL REFERENCES warehouses(id) ON DELETE CASCADE,
  offer_id          bigint NOT NULL REFERENCES product_offers(id) ON DELETE CASCADE,
  qty               int NOT NULL DEFAULT 0 CHECK (qty >= 0),
  reserved          int NOT NULL DEFAULT 0 CHECK (reserved >= 0),   -- comprometido en pedidos
  safety_stock      int NOT NULL DEFAULT 0 CHECK (safety_stock >= 0),
  available         int GENERATED ALWAYS AS (qty - reserved - safety_stock) STORED,
  replenishment_eta date,                       -- reabasto comprometido por el distribuidor
  source            text NOT NULL DEFAULT 'feed' CHECK (source IN ('feed','manual','reservation')),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (warehouse_id, offer_id),
  CHECK (reserved + safety_stock <= qty)
);

-- ---------------------------------------------------------------------
-- Carrito y pedidos
-- ---------------------------------------------------------------------
CREATE TABLE carts (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id        bigint REFERENCES accounts(id),
  user_id           bigint REFERENCES users(id),
  currency          char(3) NOT NULL DEFAULT 'MXN',
  status            text NOT NULL DEFAULT 'open' CHECK (status IN ('open','converted','abandoned')),
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE cart_items (
  id                bigserial PRIMARY KEY,
  cart_id           uuid NOT NULL REFERENCES carts(id) ON DELETE CASCADE,
  product_id        bigint NOT NULL REFERENCES products(id),
  offer_id          bigint REFERENCES product_offers(id),
  qty               int NOT NULL CHECK (qty > 0),
  unit_price        numeric(14,2) NOT NULL,
  UNIQUE (cart_id, product_id)
);

CREATE TABLE orders (
  id                bigserial PRIMARY KEY,
  order_number      text NOT NULL UNIQUE,      -- IAMET-2026-000123
  account_id        bigint NOT NULL REFERENCES accounts(id),
  user_id           bigint NOT NULL REFERENCES users(id),
  status            order_status NOT NULL DEFAULT 'draft',
  currency          char(3) NOT NULL DEFAULT 'MXN',
  subtotal          numeric(14,2) NOT NULL DEFAULT 0,
  discount_total    numeric(14,2) NOT NULL DEFAULT 0,
  tax_total         numeric(14,2) NOT NULL DEFAULT 0,
  shipping_total    numeric(14,2) NOT NULL DEFAULT 0,
  points_applied    numeric(14,2) NOT NULL DEFAULT 0,
  credit_applied    numeric(14,2) NOT NULL DEFAULT 0,
  online_applied    numeric(14,2) NOT NULL DEFAULT 0,
  total             numeric(14,2) NOT NULL DEFAULT 0,
  shipping_address  jsonb,
  notes             text,
  expires_at        timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  -- En borrador/pendiente la suma puede ser menor; al confirmar el checkout debe cuadrar.
  CHECK (points_applied + credit_applied + online_applied <= total)
);

CREATE TABLE order_items (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id        bigint NOT NULL REFERENCES products(id),
  offer_id          bigint REFERENCES product_offers(id),
  sku               text NOT NULL,
  title             text NOT NULL,             -- copia congelada
  qty               int NOT NULL CHECK (qty > 0),
  unit_price        numeric(14,2) NOT NULL,
  tax_rate          numeric(5,4) NOT NULL DEFAULT 0.16,
  tax_amount        numeric(14,2) NOT NULL DEFAULT 0,
  line_total        numeric(14,2) NOT NULL,
  points_eligible   boolean NOT NULL DEFAULT true
);

-- Cada pedido puede tener N destinos; cada destino genera sus propios envíos.
CREATE TABLE order_deliveries (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  sequence          int NOT NULL,               -- 1..N, orden en que se capturó
  label             text NOT NULL,              -- "Oficina Tijuana", "Almacén CDMX"
  recipient_name    text NOT NULL,
  recipient_phone   text,
  address_id        bigint REFERENCES addresses(id),
  address_snapshot  jsonb NOT NULL,             -- congelado al confirmar: calle, colonia, ciudad, estado, CP
  delivery_notes    text,
  requested_date    date,
  method            delivery_method NOT NULL DEFAULT 'parcel',
  carrier           text,
  service           text,
  shipping_cost     numeric(14,2) NOT NULL DEFAULT 0 CHECK (shipping_cost >= 0),
  eta_days          int,
  status            delivery_status NOT NULL DEFAULT 'pending',
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (order_id, sequence)
);

-- Reparto de cada línea del pedido entre destinos y almacenes.
-- Regla: sum(delivery_lines.qty) por order_item = order_items.qty al confirmar.
CREATE TABLE delivery_lines (
  id                bigserial PRIMARY KEY,
  delivery_id       bigint NOT NULL REFERENCES order_deliveries(id) ON DELETE CASCADE,
  order_item_id     bigint NOT NULL REFERENCES order_items(id) ON DELETE CASCADE,
  warehouse_id      bigint NOT NULL REFERENCES warehouses(id),
  qty               int NOT NULL CHECK (qty > 0),
  status            delivery_status NOT NULL DEFAULT 'allocated',
  created_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (delivery_id, order_item_id, warehouse_id)
);

CREATE TABLE shipping_quotes (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  delivery_id       bigint REFERENCES order_deliveries(id) ON DELETE CASCADE,
  carrier           text NOT NULL,
  service           text NOT NULL,
  cost              numeric(14,2) NOT NULL CHECK (cost >= 0),
  eta_days          int NOT NULL,
  quoted_at         timestamptz NOT NULL DEFAULT now(),
  selected          boolean NOT NULL DEFAULT false
);

-- Apartado de existencias mientras la orden vive (se libera a los 60 min o al cancelar).
CREATE TABLE stock_reservations (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  order_item_id     bigint REFERENCES order_items(id) ON DELETE CASCADE,
  warehouse_id      bigint NOT NULL REFERENCES warehouses(id),
  offer_id          bigint NOT NULL REFERENCES product_offers(id),
  qty               int NOT NULL CHECK (qty > 0),
  status            text NOT NULL DEFAULT 'active' CHECK (status IN ('active','consumed','released','expired')),
  expires_at        timestamptz NOT NULL DEFAULT now() + interval '60 minutes',
  created_at        timestamptz NOT NULL DEFAULT now(),
  released_at       timestamptz
);

CREATE TABLE order_payment_allocations (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  method            payment_method NOT NULL,
  amount            numeric(14,2) NOT NULL CHECK (amount > 0),
  points_used       int,
  reference         text,                      -- payment intent, movimiento de crédito, etc.
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE payments (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id),
  provider          text NOT NULL CHECK (provider IN ('mercadopago','conekta','stripe','manual')),
  provider_payment_id text,
  method            payment_method NOT NULL,
  amount            numeric(14,2) NOT NULL,
  fee               numeric(14,2),
  status            payment_status NOT NULL DEFAULT 'pending',
  raw_payload       jsonb,
  paid_at           timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_payment_id)
);

CREATE TABLE payment_intents (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id          bigint NOT NULL REFERENCES orders(id),
  provider          text NOT NULL,
  idempotency_key   text NOT NULL UNIQUE,
  amount            numeric(14,2) NOT NULL,
  status            payment_status NOT NULL DEFAULT 'pending',
  checkout_url      text,
  expires_at        timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE webhook_events (
  id                bigserial PRIMARY KEY,
  provider          text NOT NULL,
  event_id          text NOT NULL,
  event_type        text,
  payload           jsonb NOT NULL,
  processed_at      timestamptz,
  error             text,
  received_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, event_id)
);

-- ---------------------------------------------------------------------
-- Facturación
-- ---------------------------------------------------------------------
CREATE TABLE invoices (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id),
  account_id        bigint NOT NULL REFERENCES accounts(id),
  uuid_sat          text UNIQUE,
  series            text,
  folio             text,
  cfdi_type         invoice_type NOT NULL DEFAULT 'PUE',
  status            cfdi_status NOT NULL DEFAULT 'draft',
  subtotal          numeric(14,2) NOT NULL,
  tax_total         numeric(14,2) NOT NULL,
  total             numeric(14,2) NOT NULL,
  currency          char(3) NOT NULL DEFAULT 'MXN',
  payment_method_sat text NOT NULL DEFAULT 'PUE',  -- PUE | PPD
  xml_url           text,
  pdf_url           text,
  stamped_at        timestamptz,
  due_date          date,
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE invoice_lines (
  id                bigserial PRIMARY KEY,
  invoice_id        bigint NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  product_id        bigint REFERENCES products(id),
  sat_product_key   text NOT NULL,
  sat_unit_key      text NOT NULL,
  description       text NOT NULL,
  qty               numeric(12,4) NOT NULL,
  unit_price        numeric(14,2) NOT NULL,
  tax_rate          numeric(5,4) NOT NULL DEFAULT 0.16,
  line_total        numeric(14,2) NOT NULL
);

CREATE TABLE payment_complements (
  id                bigserial PRIMARY KEY,
  invoice_id        bigint NOT NULL REFERENCES invoices(id),
  uuid_sat          text UNIQUE,
  amount            numeric(14,2) NOT NULL,
  paid_at           timestamptz NOT NULL,
  xml_url           text,
  status            cfdi_status NOT NULL DEFAULT 'draft',
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE credit_notes (
  id                bigserial PRIMARY KEY,
  invoice_id        bigint NOT NULL REFERENCES invoices(id),
  uuid_sat          text UNIQUE,
  amount            numeric(14,2) NOT NULL,
  reason            text NOT NULL,
  xml_url           text,
  status            cfdi_status NOT NULL DEFAULT 'draft',
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE returns (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id),
  status            text NOT NULL DEFAULT 'requested' CHECK (status IN ('requested','approved','received','refunded','rejected')),
  reason            text,
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE return_items (
  id                bigserial PRIMARY KEY,
  return_id         bigint NOT NULL REFERENCES returns(id) ON DELETE CASCADE,
  order_item_id     bigint NOT NULL REFERENCES order_items(id),
  qty               int NOT NULL CHECK (qty > 0),
  amount            numeric(14,2) NOT NULL
);

CREATE TABLE shipments (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id),
  delivery_id       bigint NOT NULL REFERENCES order_deliveries(id),
  warehouse_id      bigint NOT NULL REFERENCES warehouses(id),
  shipment_number   text NOT NULL UNIQUE,      -- ENV-2026-000123-2 (destino 2)
  carrier           text,
  service           text,
  tracking_number   text,
  label_url         text,                      -- guía PDF en R2
  shipped_by        text NOT NULL DEFAULT 'distribuidor' CHECK (shipped_by IN ('distribuidor','iamet')),
  distributor_ref   text,                      -- folleto/remisión del distribuidor
  shipping_cost     numeric(14,2) NOT NULL DEFAULT 0 CHECK (shipping_cost >= 0),
  packages          int NOT NULL DEFAULT 1 CHECK (packages > 0),
  weight_kg         numeric(8,2),
  status            delivery_status NOT NULL DEFAULT 'pending',
  shipped_at        timestamptz,
  delivered_at      timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- Órdenes de compra a distribuidores (los almacenes son de ellos)
-- ---------------------------------------------------------------------
CREATE TABLE purchase_orders (
  id                bigserial PRIMARY KEY,
  po_number         text NOT NULL UNIQUE,      -- OC-2026-000123
  order_id          bigint NOT NULL REFERENCES orders(id),
  delivery_id       bigint NOT NULL REFERENCES order_deliveries(id),
  distributor_id    bigint NOT NULL REFERENCES distributors(id),
  warehouse_id      bigint NOT NULL REFERENCES warehouses(id),
  status            po_status NOT NULL DEFAULT 'draft',
  currency          char(3) NOT NULL DEFAULT 'MXN',
  subtotal          numeric(14,2) NOT NULL DEFAULT 0,
  tax_total         numeric(14,2) NOT NULL DEFAULT 0,
  total             numeric(14,2) NOT NULL DEFAULT 0,
  distributor_ref   text,                      -- folio que devuelve el distribuidor
  expected_ship_date date,
  sent_at           timestamptz,
  confirmed_at      timestamptz,
  shipped_at        timestamptz,
  received_at       timestamptz,
  rejection_reason  text,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE purchase_order_lines (
  id                bigserial PRIMARY KEY,
  purchase_order_id bigint NOT NULL REFERENCES purchase_orders(id) ON DELETE CASCADE,
  order_item_id     bigint NOT NULL REFERENCES order_items(id),
  distributor_sku   text NOT NULL,
  qty               int NOT NULL CHECK (qty > 0),
  unit_cost         numeric(14,2) NOT NULL CHECK (unit_cost >= 0),
  line_total        numeric(14,2) NOT NULL
);

-- ---------------------------------------------------------------------
-- Cotizaciones
-- ---------------------------------------------------------------------
CREATE TABLE quotes (
  id                bigserial PRIMARY KEY,
  quote_number      text NOT NULL UNIQUE,      -- COT-2026-000123
  account_id        bigint NOT NULL REFERENCES accounts(id),
  user_id           bigint NOT NULL REFERENCES users(id),
  status            quote_status NOT NULL DEFAULT 'draft',
  currency          char(3) NOT NULL DEFAULT 'MXN',
  subtotal          numeric(14,2) NOT NULL DEFAULT 0,
  discount_total    numeric(14,2) NOT NULL DEFAULT 0,
  tax_total         numeric(14,2) NOT NULL DEFAULT 0,
  shipping_total    numeric(14,2) NOT NULL DEFAULT 0,
  total             numeric(14,2) NOT NULL DEFAULT 0,
  valid_until       date NOT NULL,
  payment_terms     text,                      -- contado, crédito 30 días, mixto
  delivery_terms    text,
  notes             text,
  snapshot          jsonb NOT NULL DEFAULT '{}'::jsonb,  -- precios, existencias y almacenes congelados
  pdf_url           text,                      -- R2: ecom/{env}/quotes/COT-2026-000123.pdf
  pdf_sha256        text,
  pdf_generated_at  timestamptz,
  order_id          bigint REFERENCES orders(id),
  sent_at           timestamptz,
  accepted_at       timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE quote_items (
  id                bigserial PRIMARY KEY,
  quote_id          bigint NOT NULL REFERENCES quotes(id) ON DELETE CASCADE,
  product_id        bigint NOT NULL REFERENCES products(id),
  offer_id          bigint REFERENCES product_offers(id),
  sku               text NOT NULL,
  title             text NOT NULL,             -- copia congelada
  qty               int NOT NULL CHECK (qty > 0),
  unit_price        numeric(14,2) NOT NULL,
  discount_pct      numeric(5,2) NOT NULL DEFAULT 0 CHECK (discount_pct >= 0 AND discount_pct <= 100),
  tax_rate          numeric(5,4) NOT NULL DEFAULT 0.16,
  line_total        numeric(14,2) NOT NULL,
  availability      jsonb,                     -- [{almacen:"TIJ",ciudad:"Tijuana",disponible:4}]
  position          int NOT NULL DEFAULT 0
);

CREATE TABLE quote_deliveries (
  id                bigserial PRIMARY KEY,
  quote_id          bigint NOT NULL REFERENCES quotes(id) ON DELETE CASCADE,
  sequence          int NOT NULL,
  label             text NOT NULL,
  address_snapshot  jsonb NOT NULL,
  shipping_cost     numeric(14,2) NOT NULL DEFAULT 0,
  eta_days          int,
  UNIQUE (quote_id, sequence)
);

-- ---------------------------------------------------------------------
-- Reportes
-- ---------------------------------------------------------------------
CREATE TABLE saved_reports (
  id                bigserial PRIMARY KEY,
  account_id        bigint REFERENCES accounts(id),   -- NULL = reporte global de IAMET
  user_id           bigint NOT NULL REFERENCES users(id),
  report_key        text NOT NULL CHECK (report_key IN ('ventas','pedidos','cotizaciones','puntos','credito','inventario','devoluciones')),
  name              text NOT NULL,
  filters           jsonb NOT NULL DEFAULT '{}'::jsonb,  -- {from,to,marca,categoria,almacen,estado,cliente,vendedor}
  is_shared         boolean NOT NULL DEFAULT false,
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE report_exports (
  id                bigserial PRIMARY KEY,
  user_id           bigint NOT NULL REFERENCES users(id),
  report_key        text NOT NULL,
  filters           jsonb NOT NULL,
  format            report_format NOT NULL,
  row_count         int,
  file_url          text,                      -- R2, URL firmada con vigencia
  created_at        timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- Puntos
-- ---------------------------------------------------------------------
CREATE TABLE points_accounts (
  id                bigserial PRIMARY KEY,
  account_id        bigint NOT NULL UNIQUE REFERENCES accounts(id) ON DELETE CASCADE,
  balance           int NOT NULL DEFAULT 0,    -- disponible
  reserved          int NOT NULL DEFAULT 0,    -- bloqueado en órdenes abiertas
  lifetime_earned   int NOT NULL DEFAULT 0,
  updated_at        timestamptz NOT NULL DEFAULT now(),
  CHECK (balance >= 0)
);

CREATE TABLE points_rules (
  id                bigserial PRIMARY KEY,
  name              text NOT NULL,
  scope             text NOT NULL CHECK (scope IN ('global','category','brand','account')),
  scope_id          bigint,
  earn_rate         numeric(6,4) NOT NULL DEFAULT 0.02,
  redemption_cap    numeric(5,4) NOT NULL DEFAULT 0.30,  -- % máximo del total
  min_redeem_points int NOT NULL DEFAULT 100,
  validity_months   int NOT NULL DEFAULT 12,
  priority          int NOT NULL DEFAULT 100,
  active            boolean NOT NULL DEFAULT true,
  valid_from        date,
  valid_to          date
);

CREATE TABLE points_ledger (
  id                bigserial PRIMARY KEY,
  account_id        bigint NOT NULL REFERENCES accounts(id),
  entry_type        points_entry_type NOT NULL,
  points            int NOT NULL,              -- con signo
  balance_after     int NOT NULL,
  source_type       text NOT NULL CHECK (source_type IN ('invoice','order','return','manual','expiry')),
  source_id         text,
  idempotency_key   text NOT NULL UNIQUE,
  expires_at        timestamptz,
  note              text,
  created_by        bigint REFERENCES users(id),
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE points_redemptions (
  id                bigserial PRIMARY KEY,
  order_id          bigint NOT NULL REFERENCES orders(id),
  account_id        bigint NOT NULL REFERENCES accounts(id),
  points            int NOT NULL CHECK (points > 0),
  amount            numeric(14,2) NOT NULL,
  status            text NOT NULL DEFAULT 'reserved' CHECK (status IN ('reserved','consumed','released')),
  created_at        timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- Crédito
-- ---------------------------------------------------------------------
CREATE TABLE credit_profiles (
  id                bigserial PRIMARY KEY,
  account_id        bigint NOT NULL UNIQUE REFERENCES accounts(id) ON DELETE CASCADE,
  status            credit_status NOT NULL DEFAULT 'sin_solicitud',
  kyc_status        kyc_status NOT NULL DEFAULT 'pendiente',
  rfc               text,
  bureau_score      int,
  internal_score    int,
  term_days         int NOT NULL DEFAULT 30,
  opened_at         timestamptz,
  suspended_at      timestamptz,
  notes             text,
  updated_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE credit_limits (
  id                bigserial PRIMARY KEY,
  credit_profile_id bigint NOT NULL REFERENCES credit_profiles(id) ON DELETE CASCADE,
  amount            numeric(14,2) NOT NULL CHECK (amount >= 0),
  valid_from        date NOT NULL DEFAULT current_date,
  valid_to          date,
  approved_by       bigint REFERENCES users(id),
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE credit_movements (
  id                bigserial PRIMARY KEY,
  credit_profile_id bigint NOT NULL REFERENCES credit_profiles(id),
  movement_type     credit_movement_type NOT NULL,
  amount            numeric(14,2) NOT NULL,    -- con signo: cargo +, pago -
  balance_after     numeric(14,2) NOT NULL,
  order_id          bigint REFERENCES orders(id),
  invoice_id        bigint REFERENCES invoices(id),
  due_date          date,
  idempotency_key   text UNIQUE,
  note              text,
  created_by        bigint REFERENCES users(id),
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE credit_statements (
  id                bigserial PRIMARY KEY,
  credit_profile_id bigint NOT NULL REFERENCES credit_profiles(id),
  period_start      date NOT NULL,
  period_end        date NOT NULL,
  opening_balance   numeric(14,2) NOT NULL,
  closing_balance   numeric(14,2) NOT NULL,
  due_amount        numeric(14,2) NOT NULL DEFAULT 0,
  pdf_url           text,
  generated_at      timestamptz NOT NULL DEFAULT now(),
  UNIQUE (credit_profile_id, period_start, period_end)
);

CREATE TABLE dunning_events (
  id                bigserial PRIMARY KEY,
  credit_profile_id bigint NOT NULL REFERENCES credit_profiles(id),
  invoice_id        bigint REFERENCES invoices(id),
  stage             text NOT NULL,             -- reminder, overdue, suspension
  channel           text NOT NULL DEFAULT 'email',
  sent_at           timestamptz NOT NULL DEFAULT now(),
  result            text
);

-- ---------------------------------------------------------------------
-- IA y auditoría
-- ---------------------------------------------------------------------
CREATE TABLE ai_sessions (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account_id        bigint REFERENCES accounts(id),
  user_id           bigint REFERENCES users(id),
  summary           text,
  started_at        timestamptz NOT NULL DEFAULT now(),
  last_activity_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE ai_messages (
  id                bigserial PRIMARY KEY,
  session_id        uuid NOT NULL REFERENCES ai_sessions(id) ON DELETE CASCADE,
  role              ai_role NOT NULL,
  content           text,
  tool_name         text,
  tool_payload      jsonb,
  tokens_in         int,
  tokens_out        int,
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE ai_tool_calls (
  id                bigserial PRIMARY KEY,
  session_id        uuid NOT NULL REFERENCES ai_sessions(id) ON DELETE CASCADE,
  tool_name         text NOT NULL,
  arguments         jsonb NOT NULL,
  result_summary    jsonb,
  latency_ms        int,
  cost_usd          numeric(10,6),
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE audit_log (
  id                bigserial PRIMARY KEY,
  actor_user_id     bigint REFERENCES users(id),
  action            text NOT NULL,
  entity            text NOT NULL,
  entity_id         text,
  before            jsonb,
  after             jsonb,
  ip                inet,
  user_agent        text,
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE settings (
  key               text PRIMARY KEY,
  value             jsonb NOT NULL,
  updated_at        timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- Índices
-- ---------------------------------------------------------------------
CREATE INDEX idx_products_category ON products(category_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_products_specs ON products USING gin(specs jsonb_path_ops);
CREATE INDEX idx_products_search ON products USING gin(search_vector);
CREATE INDEX idx_products_title_trgm ON products USING gin(title gin_trgm_ops);
CREATE INDEX idx_offers_product ON product_offers(product_id) WHERE active;
CREATE INDEX idx_offers_stock ON product_offers(product_id, branch) WHERE active AND stock > 0;
CREATE INDEX idx_orders_account ON orders(account_id, created_at DESC);
CREATE INDEX idx_orders_status ON orders(status);
CREATE INDEX idx_orders_created ON orders(created_at);
CREATE INDEX idx_stock_offer ON stock_levels(offer_id) WHERE available > 0;
CREATE INDEX idx_stock_warehouse ON stock_levels(warehouse_id, offer_id);
CREATE INDEX idx_deliveries_order ON order_deliveries(order_id);
CREATE INDEX idx_delivery_lines_item ON delivery_lines(order_item_id);
CREATE INDEX idx_shipments_order ON shipments(order_id);
CREATE INDEX idx_purchase_orders_dist ON purchase_orders(distributor_id, created_at DESC);
CREATE INDEX idx_purchase_orders_status ON purchase_orders(status);
CREATE INDEX idx_quotes_account ON quotes(account_id, created_at DESC);
CREATE INDEX idx_quotes_status ON quotes(status, valid_until);
CREATE INDEX idx_report_exports_user ON report_exports(user_id, created_at DESC);
CREATE INDEX idx_points_ledger_account ON points_ledger(account_id, created_at DESC);
CREATE INDEX idx_credit_movements_profile ON credit_movements(credit_profile_id, created_at DESC);
CREATE INDEX idx_ai_messages_session ON ai_messages(session_id, created_at);
CREATE INDEX idx_audit_entity ON audit_log(entity, entity_id);
CREATE INDEX idx_webhook_processed ON webhook_events(processed_at) WHERE processed_at IS NULL;
CREATE INDEX idx_embeddings_hnsw ON product_embeddings USING hnsw (embedding vector_cosine_ops);

-- ---------------------------------------------------------------------
-- Triggers updated_at
-- ---------------------------------------------------------------------
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['distributors','distributor_feeds','products','accounts','users','carts','orders','points_accounts','fiscal_profiles','warehouses','stock_levels','order_deliveries','shipments','purchase_orders','quotes','saved_reports']
  LOOP
    EXECUTE format('CREATE TRIGGER trg_%s_updated BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION set_updated_at();', t, t);
  END LOOP;
END $$;

-- ---------------------------------------------------------------------
-- Vistas para reportes (filtros: mes, marca, almacén, estado)
-- ---------------------------------------------------------------------
CREATE VIEW v_stock_available AS
SELECT w.code AS almacen,
       w.name AS almacen_nombre,
       w.city AS ciudad,
       w.state AS estado,
       p.sku,
       p.title,
       o.id AS offer_id,
       s.available AS disponible,
       s.updated_at
FROM stock_levels s
JOIN warehouses w ON w.id = s.warehouse_id AND w.active
JOIN product_offers o ON o.id = s.offer_id
JOIN products p ON p.id = o.product_id
WHERE s.available > 0;

CREATE VIEW v_sales_monthly AS
SELECT date_trunc('month', o.created_at)::date AS mes,
       count(*) AS pedidos,
       sum(o.total) AS importe,
       sum(o.points_applied) AS puntos_usados,
       sum(o.credit_applied) AS credito_usado
FROM orders o
WHERE o.status IN ('paid','partially_paid','invoiced','fulfilled','closed')
GROUP BY 1;

CREATE VIEW v_sales_by_brand AS
SELECT date_trunc('month', o.created_at)::date AS mes,
       coalesce(b.name, 'Sin marca') AS marca,
       sum(oi.qty) AS piezas,
       sum(oi.line_total) AS importe
FROM order_items oi
JOIN orders o ON o.id = oi.order_id
JOIN products p ON p.id = oi.product_id
LEFT JOIN brands b ON b.id = p.brand_id
WHERE o.status IN ('paid','partially_paid','invoiced','fulfilled','closed')
GROUP BY 1, 2;

CREATE VIEW v_quotes_monthly AS
SELECT date_trunc('month', q.created_at)::date AS mes,
       q.status,
       count(*) AS cotizaciones,
       sum(q.total) AS importe
FROM quotes q
GROUP BY 1, 2;

CREATE VIEW v_deliveries_by_state AS
SELECT coalesce(d.address_snapshot->>'state', 'sin estado') AS estado,
       count(*) AS destinos,
       sum(d.shipping_cost) AS flete
FROM order_deliveries d
GROUP BY 1;

CREATE VIEW v_purchases_by_distributor AS
SELECT date_trunc('month', po.created_at)::date AS mes,
       d.name AS distribuidor,
       count(DISTINCT po.id) AS ordenes_compra,
       sum(po.total) AS compra
FROM purchase_orders po
JOIN distributors d ON d.id = po.distributor_id
WHERE po.status NOT IN ('cancelled','rejected')
GROUP BY 1, 2;

-- ---------------------------------------------------------------------
-- Parámetros iniciales
-- ---------------------------------------------------------------------
INSERT INTO settings(key, value) VALUES
  ('points.value_mxn', '1'::jsonb),
  ('points.default_rate', '0.02'::jsonb),
  ('points.redemption_cap', '0.30'::jsonb),
  ('credit.default_term_days', '30'::jsonb),
  ('credit.reservation_ttl_hours', '48'::jsonb),
  ('checkout.order_ttl_minutes', '60'::jsonb),
  ('inventory.allocation_strategy', '"nearest_with_stock"'::jsonb),
  ('inventory.allow_partial', 'true'::jsonb),
  ('quote.validity_days', '15'::jsonb),
  ('shipping.free_threshold_mxn', '0'::jsonb)
ON CONFLICT (key) DO NOTHING;
