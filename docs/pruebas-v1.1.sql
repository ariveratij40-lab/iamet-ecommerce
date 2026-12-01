-- Prueba funcional v1.1: almacenes de distribuidores, entrega multi-destino,
-- órdenes de compra, cotización y reportes. Repetible: usa subconsultas por clave única.
BEGIN;
SET search_path = ecom, public;

INSERT INTO distributors (code, name, feed_type) VALUES ('DEMO', 'Distribuidor Demo', 'api');
INSERT INTO distributors (code, name, feed_type) VALUES ('TEC', 'Tecnología del Bajío', 'csv');
INSERT INTO brands (name, slug) VALUES ('Lenovo', 'lenovo');
INSERT INTO categories (name, slug, path) VALUES ('Laptops', 'laptops', '/laptops');
INSERT INTO products (sku, brand_id, category_id, title, slug, status)
  VALUES ('IAM-LNV-001',
          (SELECT id FROM brands WHERE slug='lenovo'),
          (SELECT id FROM categories WHERE slug='laptops'),
          'ThinkPad P16 i9 128 GB', 'thinkpad-p16', 'published');
INSERT INTO product_offers (product_id, distributor_id, distributor_sku, cost, list_price, stock, branch, active)
  VALUES ((SELECT id FROM products WHERE sku='IAM-LNV-001'),
          (SELECT id FROM distributors WHERE code='DEMO'),
          'LNV-001', 52000, 64900, 9, 'TIJ', true);

INSERT INTO accounts (type, legal_name, rfc, status) VALUES ('b2b', 'Comercializadora del Norte SA', 'CDN010101ABC', 'active');
INSERT INTO users (account_id, email, password_hash, full_name, role)
  VALUES ((SELECT id FROM accounts WHERE rfc='CDN010101ABC'), 'compras@cdn.mx', 'argon2id$demo', 'Ana Ruiz', 'cliente_b2b');
INSERT INTO addresses (account_id, label, street, city, state, postal_code)
  VALUES ((SELECT id FROM accounts WHERE rfc='CDN010101ABC'), 'Oficina Tijuana', 'Av. Revolución 100', 'Tijuana', 'Baja California', '22000');
INSERT INTO addresses (account_id, label, street, city, state, postal_code)
  VALUES ((SELECT id FROM accounts WHERE rfc='CDN010101ABC'), 'Almacén CDMX', 'Eje 5 Sur 220', 'Ciudad de México', 'Ciudad de México', '06800');

-- Almacenes: son de los distribuidores, no de IAMET.
INSERT INTO warehouses (distributor_id, code, external_code, name, city, state, postal_code, priority, supports_pickup, is_pickup_point)
  VALUES ((SELECT id FROM distributors WHERE code='DEMO'), 'TIJ', 'SUC-TIJ', 'Sucursal Tijuana · Demo', 'Tijuana', 'Baja California', '22000', 10, true, true);
INSERT INTO warehouses (distributor_id, code, external_code, name, city, state, postal_code, priority)
  VALUES ((SELECT id FROM distributors WHERE code='TEC'), 'GDL', 'GDL-01', 'Cedis Guadalajara · Tecnología del Bajío', 'Guadalajara', 'Jalisco', '44100', 20);
INSERT INTO warehouses (distributor_id, code, external_code, name, city, state, postal_code, priority, supports_pickup, is_pickup_point)
  VALUES ((SELECT id FROM distributors WHERE code='DEMO'), 'CDMX-S', 'SUC-CDMX', 'Sucursal CDMX Sur · Demo', 'Ciudad de México', 'Ciudad de México', '06800', 30, true, true);

-- Existencias: 4 en Tijuana (Demo), 1 en Guadalajara (Tecnología del Bajío), 2 en CDMX Sur (1 reservado)
INSERT INTO stock_levels (warehouse_id, offer_id, qty) VALUES ((SELECT id FROM warehouses WHERE code='TIJ'), (SELECT id FROM product_offers WHERE distributor_sku='LNV-001'), 4);
INSERT INTO stock_levels (warehouse_id, offer_id, qty) VALUES ((SELECT id FROM warehouses WHERE code='GDL'), (SELECT id FROM product_offers WHERE distributor_sku='LNV-001'), 1);
INSERT INTO stock_levels (warehouse_id, offer_id, qty, reserved) VALUES ((SELECT id FROM warehouses WHERE code='CDMX-S'), (SELECT id FROM product_offers WHERE distributor_sku='LNV-001'), 2, 1);

-- Pedido con dos destinos
INSERT INTO orders (order_number, account_id, user_id, status, subtotal, tax_total, shipping_total, total)
  VALUES ('IAMET-2026-000001', (SELECT id FROM accounts WHERE rfc='CDN010101ABC'), (SELECT id FROM users WHERE email='compras@cdn.mx'),
          'pending_payment', 90000, 14400, 830, 105230);
INSERT INTO order_items (order_id, product_id, offer_id, sku, title, qty, unit_price, tax_amount, line_total)
  VALUES ((SELECT id FROM orders WHERE order_number='IAMET-2026-000001'), (SELECT id FROM products WHERE sku='IAM-LNV-001'),
          (SELECT id FROM product_offers WHERE distributor_sku='LNV-001'), 'IAM-LNV-001', 'ThinkPad P16 i9 128 GB', 5, 58900, 47120, 294500);
INSERT INTO order_items (order_id, product_id, offer_id, sku, title, qty, unit_price, tax_amount, line_total)
  VALUES ((SELECT id FROM orders WHERE order_number='IAMET-2026-000001'), (SELECT id FROM products WHERE sku='IAM-LNV-001'),
          (SELECT id FROM product_offers WHERE distributor_sku='LNV-001'), 'IAM-LNV-001', 'ThinkPad P16 i9 128 GB', 1, 58900, 9424, 58900);

INSERT INTO order_deliveries (order_id, sequence, label, recipient_name, address_id, address_snapshot, shipping_cost, eta_days)
  VALUES ((SELECT id FROM orders WHERE order_number='IAMET-2026-000001'), 1, 'Oficina Tijuana', 'Ana Ruiz',
          (SELECT id FROM addresses WHERE label='Oficina Tijuana'),
          '{"street":"Av. Revolución 100","city":"Tijuana","state":"Baja California","postal_code":"22000"}', 450, 2);
INSERT INTO order_deliveries (order_id, sequence, label, recipient_name, address_id, address_snapshot, shipping_cost, eta_days)
  VALUES ((SELECT id FROM orders WHERE order_number='IAMET-2026-000001'), 2, 'Almacén CDMX', 'Luis Soto',
          (SELECT id FROM addresses WHERE label='Almacén CDMX'),
          '{"street":"Eje 5 Sur 220","city":"Ciudad de México","state":"Ciudad de México","postal_code":"06800"}', 380, 1);

-- Línea 1 (5 piezas) se parte: 4 desde Tijuana (Demo) + 1 desde Guadalajara (Tecnología del Bajío), ambas al destino 1
-- Línea 2 (1 pieza) sale de CDMX Sur al destino 2
INSERT INTO delivery_lines (delivery_id, order_item_id, warehouse_id, qty)
  SELECT d.id, i.id, w.id, v.qty
  FROM (VALUES (1, 1, 1, 4), (1, 1, 2, 1), (2, 2, 3, 1)) AS v(delivery_seq, item_no, wh_no, qty)
  JOIN order_deliveries d ON d.order_id = (SELECT id FROM orders WHERE order_number='IAMET-2026-000001') AND d.sequence = v.delivery_seq
  JOIN (SELECT id, row_number() OVER (ORDER BY id) AS n FROM order_items WHERE order_id = (SELECT id FROM orders WHERE order_number='IAMET-2026-000001')) i ON i.n = v.item_no
  JOIN (SELECT id, row_number() OVER (ORDER BY priority) AS n FROM warehouses) w ON w.n = v.wh_no;

INSERT INTO stock_reservations (order_id, order_item_id, warehouse_id, offer_id, qty)
  VALUES ((SELECT id FROM orders WHERE order_number='IAMET-2026-000001'), (SELECT min(id) FROM order_items WHERE order_id=(SELECT id FROM orders WHERE order_number='IAMET-2026-000001')),
          (SELECT id FROM warehouses WHERE code='TIJ'), (SELECT id FROM product_offers WHERE distributor_sku='LNV-001'), 4);

INSERT INTO shipments (order_id, delivery_id, warehouse_id, shipment_number, carrier, tracking_number, shipped_by, distributor_ref, shipping_cost, packages)
  VALUES ((SELECT id FROM orders WHERE order_number='IAMET-2026-000001'),
          (SELECT id FROM order_deliveries WHERE order_id=(SELECT id FROM orders WHERE order_number='IAMET-2026-000001') AND sequence=1),
          (SELECT id FROM warehouses WHERE code='TIJ'), 'ENV-2026-000001-1', 'DHL', 'DHL123456789', 'distribuidor', 'DEMO-88231', 450, 1);
INSERT INTO shipments (order_id, delivery_id, warehouse_id, shipment_number, carrier, tracking_number, shipped_by, distributor_ref, shipping_cost, packages)
  VALUES ((SELECT id FROM orders WHERE order_number='IAMET-2026-000001'),
          (SELECT id FROM order_deliveries WHERE order_id=(SELECT id FROM orders WHERE order_number='IAMET-2026-000001') AND sequence=1),
          (SELECT id FROM warehouses WHERE code='GDL'), 'ENV-2026-000001-2', 'FedEx', 'FDX555000111', 'distribuidor', 'TEC-4410', 320, 1);

-- Órdenes de compra: una por distribuidor y destino
INSERT INTO purchase_orders (po_number, order_id, delivery_id, distributor_id, warehouse_id, status, subtotal, tax_total, total, distributor_ref, confirmed_at)
  VALUES ('OC-2026-000001', (SELECT id FROM orders WHERE order_number='IAMET-2026-000001'),
          (SELECT id FROM order_deliveries WHERE order_id=(SELECT id FROM orders WHERE order_number='IAMET-2026-000001') AND sequence=1),
          (SELECT id FROM distributors WHERE code='DEMO'), (SELECT id FROM warehouses WHERE code='TIJ'),
          'confirmed', 208000, 33280, 241280, 'DEMO-88231', now());
INSERT INTO purchase_orders (po_number, order_id, delivery_id, distributor_id, warehouse_id, status, subtotal, tax_total, total, distributor_ref, confirmed_at)
  VALUES ('OC-2026-000002', (SELECT id FROM orders WHERE order_number='IAMET-2026-000001'),
          (SELECT id FROM order_deliveries WHERE order_id=(SELECT id FROM orders WHERE order_number='IAMET-2026-000001') AND sequence=1),
          (SELECT id FROM distributors WHERE code='TEC'), (SELECT id FROM warehouses WHERE code='GDL'),
          'confirmed', 52000, 8320, 60320, 'TEC-4410', now());
INSERT INTO purchase_orders (po_number, order_id, delivery_id, distributor_id, warehouse_id, status, subtotal, tax_total, total)
  VALUES ('OC-2026-000003', (SELECT id FROM orders WHERE order_number='IAMET-2026-000001'),
          (SELECT id FROM order_deliveries WHERE order_id=(SELECT id FROM orders WHERE order_number='IAMET-2026-000001') AND sequence=2),
          (SELECT id FROM distributors WHERE code='DEMO'), (SELECT id FROM warehouses WHERE code='CDMX-S'),
          'sent', 52000, 8320, 60320);

INSERT INTO purchase_order_lines (purchase_order_id, order_item_id, distributor_sku, qty, unit_cost, line_total)
  SELECT po.id, i.id, 'LNV-001', v.qty, 52000, v.qty * 52000
  FROM (VALUES ('OC-2026-000001', 1, 4), ('OC-2026-000002', 1, 1), ('OC-2026-000003', 2, 1)) AS v(po, item_no, qty)
  JOIN purchase_orders po ON po.po_number = v.po
  JOIN (SELECT id, row_number() OVER (ORDER BY id) AS n FROM order_items WHERE order_id = (SELECT id FROM orders WHERE order_number='IAMET-2026-000001')) i ON i.n = v.item_no;

-- Cotización con dos destinos y PDF
INSERT INTO quotes (quote_number, account_id, user_id, status, subtotal, tax_total, shipping_total, total, valid_until, payment_terms, snapshot, pdf_url, pdf_sha256)
  VALUES ('COT-2026-000001', (SELECT id FROM accounts WHERE rfc='CDN010101ABC'), (SELECT id FROM users WHERE email='compras@cdn.mx'),
          'sent', 294500, 47120, 830, 342450, current_date + 15, 'crédito 30 días',
          '{"prices_locked":true,"stock":[{"almacen":"TIJ","distribuidor":"DEMO","disponible":4},{"almacen":"GDL","distribuidor":"TEC","disponible":1}]}',
          'https://assets.iamet.mx/ecom/staging/quotes/COT-2026-000001.pdf', 'sha256-demo');
INSERT INTO quote_items (quote_id, product_id, offer_id, sku, title, qty, unit_price, line_total, availability)
  VALUES ((SELECT id FROM quotes WHERE quote_number='COT-2026-000001'), (SELECT id FROM products WHERE sku='IAM-LNV-001'),
          (SELECT id FROM product_offers WHERE distributor_sku='LNV-001'), 'IAM-LNV-001', 'ThinkPad P16 i9 128 GB', 5, 58900, 294500,
          '[{"almacen":"TIJ","distribuidor":"DEMO","disponible":4},{"almacen":"GDL","distribuidor":"TEC","disponible":1}]');
INSERT INTO quote_deliveries (quote_id, sequence, label, address_snapshot, shipping_cost, eta_days)
  VALUES ((SELECT id FROM quotes WHERE quote_number='COT-2026-000001'), 1, 'Oficina Tijuana', '{"city":"Tijuana","state":"Baja California"}', 450, 2);
INSERT INTO quote_deliveries (quote_id, sequence, label, address_snapshot, shipping_cost, eta_days)
  VALUES ((SELECT id FROM quotes WHERE quote_number='COT-2026-000001'), 2, 'Almacén CDMX', '{"city":"Ciudad de México","state":"Ciudad de México"}', 380, 1);

-- Reportes
INSERT INTO saved_reports (account_id, user_id, report_key, name, filters)
  VALUES ((SELECT id FROM accounts WHERE rfc='CDN010101ABC'), (SELECT id FROM users WHERE email='compras@cdn.mx'),
          'ventas', 'Ventas por marca 2026', '{"from":"2026-01-01","to":"2026-12-31","marca":"Lenovo"}');
INSERT INTO report_exports (user_id, report_key, filters, format, row_count, file_url)
  VALUES ((SELECT id FROM users WHERE email='compras@cdn.mx'), 'inventario', '{"almacen":"TIJ"}', 'xlsx', 120,
          'https://assets.iamet.mx/ecom/staging/reports/inv-2026-11.xlsx');

-- Verificaciones
UPDATE orders SET status='paid' WHERE order_number='IAMET-2026-000001';
SELECT 'disponible_por_almacen' AS prueba, w.code, d.name AS distribuidor, s.available
  FROM stock_levels s JOIN warehouses w ON w.id=s.warehouse_id JOIN distributors d ON d.id=w.distributor_id ORDER BY w.priority;
SELECT 'reparto_por_linea' AS prueba, order_item_id, sum(qty) AS piezas FROM delivery_lines GROUP BY 1,2 ORDER BY 2;
SELECT 'envios' AS prueba, count(*) AS total FROM shipments;
SELECT 'ordenes_compra' AS prueba, po_number, status, total FROM purchase_orders ORDER BY po_number;
SELECT 'compras_por_distribuidor' AS prueba, distribuidor, ordenes_compra, compra FROM v_purchases_by_distributor ORDER BY distribuidor;
SELECT 'cotizacion' AS prueba, cotizaciones, importe FROM v_quotes_monthly;
SELECT 'marca' AS prueba, marca, piezas FROM v_sales_by_brand;
SELECT 'destinos' AS prueba, estado, destinos, flete FROM v_deliveries_by_state;
ROLLBACK;
