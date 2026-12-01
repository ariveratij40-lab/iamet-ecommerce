# ecom.iamet.mx — Arquitectura y stack de construcción

**Versión:** 1.1 · **Fecha:** 30 de noviembre de 2026  
**Destino:** VPS IONOS de IAMET  
**Alcance:** tienda B2B/B2C con catálogo multi-distribuidor, perfiles de cliente, puntos por factura pagada, línea de crédito, checkout con tres vías de pago, inventario por almacén con entrega en varias direcciones de la república, cotizaciones en PDF, módulo de reportes y agente de IA con búsqueda asistida.

---

## 1. Resumen ejecutivo

La tienda se construirá como un **monolito modular** (no microservicios) sobre **Next.js 16 + NestJS 12 + PostgreSQL 17**, desplegado con **Docker Compose** en el VPS IONOS, reutilizando la infraestructura existente (`infra_network`, `global_nginx`, `global_postgres_db`) y **Cloudflare R2** para imágenes y documentos.

Cuatro capacidades son las que realmente definen el proyecto y por eso se diseñan como dominios de primera clase, no como “plugins”:

1. **Catálogo multi-distribuidor e inventario por almacén.** Cada distribuidor entrega su catálogo en un formato distinto (API, CSV, XLSX, XML/EDI). El sistema lo normaliza a un catálogo canónico, conserva la oferta original (costo, precio, stock, sucursal) y resuelve duplicados por GTIN/modelo. El stock se guarda por **almacén de cada distribuidor** en toda la república, y el pedido se puede entregar en varias direcciones.
2. **Motor de puntos.** Libro mayor (ledger) inmutable, no un simple campo “puntos” en la tabla de clientes. Se acredita con la factura pagada, se revierte con notas de crédito y expira por antigüedad.
3. **Motor de crédito.** Cupo por cliente con KYC, reserva al confirmar pedido, captura al facturar, liberación por cancelación y antigüedad de saldos con suspensión automática.
4. **Agente de IA.** No es un chatbot genérico: es un agente con herramientas sobre el catálogo real (búsqueda híbrida, stock por sucursal, comparador de especificaciones, armado de *bundles* y consulta de crédito/puntos del cliente), con reglas estrictas de “solo existe lo que está en base de datos”.

Transversales a lo anterior, dos módulos comerciales completan la operación: **cotizaciones en PDF** con precios y existencias congeladas, y un **módulo de reportes** con filtros por mes, año, marca, almacén y estatus, exportable a CSV, XLSX y PDF.

**Decisión de fondo:** construir a medida en lugar de partir de Medusa/Shopify. La razón es que el negocio no es “vender productos”, es **vender financiado con puntos y crédito sobre un catálogo que pertenece a terceros**. Los tres motores (catálogo, puntos, crédito) son propietarios y transversales; forzarlos dentro de un framework de e-commerce cuesta más que escribirlos. Medusa v2 queda documentado como alternativa en la sección 3.3.

---

## 2. Objetivos y alcance funcional

### 2.1 Módulos del portal

| Módulo | Funcionalidad | Usuario |
|---|---|---|
| **Tienda** | Búsqueda con facetas, ficha de producto, comparador, existencias por almacén (ciudad y piezas), carrito, favoritos, listas de compra | Cliente final y B2B |
| **Cuenta** | Perfil, direcciones múltiples, datos fiscales (RFC, régimen, constancia), listas de precios asignadas, pedidos, facturas, estado de cuenta | Cliente |
| **Puntos** | Saldo, historial de movimientos, reglas de acumulación, canje en carrito | Cliente |
| **Crédito** | Solicitud, documentos KYC, cupo autorizado, saldo disponible, vencimientos, estado de cuenta PDF | Cliente y crédito |
| **Checkout** | Tres vías (puntos, crédito, pago en línea), combinaciones y entrega en varias direcciones de la república | Cliente |
| **Cotizaciones** | Cotizador con precios y existencias congeladas, PDF descargable, vigencia, envío y conversión a pedido | Cliente y comercial |
| **Reportes** | Ventas, pedidos, cotizaciones, puntos, crédito, inventario por almacén y devoluciones, con filtros y exportación | Cliente y operaciones |
| **Asistente IA** | Búsqueda en lenguaje natural, comparativas, sugerencias de complementos, agregar al carrito con confirmación | Cliente |
| **Admin catálogo** | Distribuidores, fuentes, mapeo de columnas, importaciones, reglas de precio/margen, publicación | Operaciones |
| **Admin comercial** | Pedidos, órdenes de compra a distribuidores, facturación CFDI, devoluciones, cupos, cobranza, campañas de puntos | Operaciones |
| **Admin contenido** | Banners, categorías, fichas enriquecidas, SEO | Marketing |

### 2.2 Roles

`superadmin`, `catalogo`, `comercial`, `credito_cobranza`, `marketing`, `soporte`, `cliente_b2b` (con subroles comprador / autorizador / pagador), `cliente_b2c`.
Permisos por recurso y acción (RBAC granular), con `audit_log` en toda operación sensible (cupo, precio, puntos manuales, factura).

---

## 3. Stack de construcción

### 3.1 Stack recomendado (versiones verificadas al 30/11/2026)

| Capa | Tecnología | Versión | Por qué |
|---|---|---|---|
| Runtime | Node.js LTS | 22.x (24 LTS si el VPS lo soporta) | Requerido por Next 16 y Medusa 2.23 |
| Frontend | **Next.js** (App Router) + **React** | 16.4.6 / 19.3.1 | SSR/ISR para SEO en fichas de producto, streaming para el chat IA |
| Lenguaje | TypeScript | 7.0.2 | Tipado extremo a extremo |
| UI | Tailwind CSS 4.3 + shadcn/ui + Lucide | 4.3.5 | Neumorfismo sutil y tema oscuro con tokens, sin pelear con CSS |
| Backend | **NestJS** (adaptador Fastify) | 12.6.3 | Módulos por dominio, DI, guards RBAC, OpenAPI |
| ORM | **Prisma** | 7.10.1 | Migraciones versionadas y tipado; SQL crudo para búsqueda vectorial |
| Validación | Zod 4 | 4.6.7 | Contratos compartidos front/back |
| Base de datos | **PostgreSQL** | 17 (contenedor global existente) | Transacciones, JSONB para especificaciones, row-level locks para cupo |
| Vectorial | **pgvector** | 0.8.7 | Búsqueda semántica del agente sin base extra |
| Caché y colas | **Redis** + **BullMQ** | 8.8 / 6.7.10 | Sesiones, rate limit, sincronizaciones, webhooks, embeddings |
| Buscador | **Meilisearch** | 1.59 | Facetas, tolerancia a errores, sinónimos en español, muy ligero |
| Almacenamiento | **Cloudflare R2** (`iamet-assets`) | — | Imágenes, PDFs, facturas; `assets.iamet.mx` |
| Imágenes | sharp (AVIF/WebP, srcset) | — | Peso y Core Web Vitals |
| Pagos | **Mercado Pago** + **Conekta** (+ Stripe opcional) | API vigente | OXXO, SPEI, tarjeta y MSI, que es lo que el mercado mexicano espera |
| Facturación | PAC (Facturama / SW Sapien / Finkok) | CFDI 4.0 | Timbrado, notas de crédito y complemento de pago |
| IA | Vercel AI SDK 7 + modelo del proveedor elegido | 7.0.186 | Tool calling, streaming y control de costo |
| Contenedores | Docker + Docker Compose | — | Igual que el resto del VPS |
| Proxy | `global_nginx` existente | — | Sin nginx interno por proyecto |
| Observabilidad | pino + Sentry + Uptime Kuma | — | Errores, trazas y disponibilidad |

### 3.2 Por qué cada pieza y no otra

**Next.js en lugar de una SPA.** Las fichas de producto necesitan SEO (son miles de SKUs) y el chat necesita streaming. Con SSR se renderiza la ficha en el servidor, se cachea con ISR y se revalida cuando cambia el precio o el stock. Una SPA obligaría a un servidor de render aparte.

**NestJS en lugar de Next API Routes.** Crédito, puntos y facturación son procesos con reglas, transacciones y auditoría; merecen un servicio propio, testeable y con workers. Además el frontend puede desplegarse y reiniciarse sin tocar el motor financiero.

**PostgreSQL global en lugar de una base por proyecto.** Ya es tu convención y aquí funciona: una base `ecom_iamet` con su rol, extensiones `pgvector`, `pg_trgm` y `unaccent`. El aislamiento se hace por base de datos y rol, no por servidor.

**Meilisearch además de Postgres.** Postgres con `tsvector` resuelve búsquedas exactas, pero no tolera errores de dedo ni ordena por relevancia comercial (margen, stock, ventas). Meilisearch se indexa desde Postgres y se reconstruye en minutos.

**pgvector para el agente.** El cliente pide “computadora core i9 con 126 GB en RAM”; eso no se busca con `LIKE`. Se combina búsqueda léxica (Meilisearch) + semántica (pgvector) y el modelo decide con ambas.

**Mercado Pago + Conekta.** Ambos cubren OXXO, SPEI, tarjeta y meses sin intereses, que en México definen la conversión. Stripe se deja como pasarela adicional para tarjetas internacionales y suscripciones, no como base.

### 3.3 Alternativas evaluadas

| Opción | Ventaja | Por qué no se elige como base |
|---|---|---|
| **Medusa v2** (2.23.1) | Carrito, pedidos, regiones y pagos ya resueltos | El catálogo multi-proveedor con ofertas por distribuidor, el ledger de puntos y el cupo con reservas no existen como módulos; habría que escribirlos igual, pero dentro de su modelo |
| **Shopify / BigCommerce** | Operación inmediata | No permite el modelo de crédito propio ni el catálogo de distribuidores con costos; comisión por transacción y datos fuera de tu control |
| **Odoo** | ERP completo | Pesado para un portal, licenciamiento por usuario y personalización costosa; mejor integrarlo después si se requiere contabilidad |
| **WooCommerce** | Ecosistema amplio | PHP y plugins para puntos/crédito con calidad desigual; difícil de auditar |

---

## 4. Arquitectura de la solución

### 4.1 Vista de componentes

![Arquitectura ecom.iamet.mx](img/arquitectura.png)

*Figura 1. Topología de despliegue: borde TLS, contenedores de aplicación y servicios de datos.*

El navegador habla **solo con `global_nginx`** (443). Nginx enruta `/` al contenedor `web` (Next.js) y `/api` al contenedor `api` (NestJS). La API es la única que escribe en PostgreSQL; el frontend nunca toca la base. `worker` consume colas de Redis para sincronizar catálogos, generar embeddings, timbrar facturas y enviar correos. Las pasarelas y el PAC entran por webhooks firmados a `/api/webhooks/*`.

### 4.2 Componentes en tiempo de ejecución

| Contenedor | Imagen / build | Puerto interno | Escala |
|---|---|---|---|
| `ecom_web_{env}` | Next.js standalone | 3000 | 1–2 réplicas |
| `ecom_api_{env}` | NestJS | 4000 | 1–2 réplicas |
| `ecom_worker_{env}` | NestJS worker | — | 1 |
| `ecom_redis_{env}` | redis:8.8-alpine | 6379 | 1 |
| `ecom_meili_{env}` | getmeili/meilisearch:v1.59.0 | 7700 | 1 |

No se crean contenedores de Nginx ni de PostgreSQL: se usan `global_nginx` y `global_postgres_db` a través de `infra_network`.

### 4.3 Flujo de una compra (resumen)

1. El cliente arma el carrito; el motor de precios aplica su lista (público, B2B, volumen) y muestra stock por sucursal.
2. En el carrito aparece el **selector de tres vías**: puntos (si hay saldo y el producto lo permite), crédito (si hay cupo y KYC aprobado) o pago en línea.
3. Al confirmar se crea la orden y se **reserva** el cupo o se **bloquean** los puntos en una transacción con `SELECT ... FOR UPDATE`.
4. Pago en línea: se genera la intención en la pasarela y se redirige/embebe el checkout; el webhook confirma y captura.
5. Crédito: la orden pasa a `por_facturar`; el área comercial timbra el CFDI (PPD) y el saldo se carga al cupo.
6. Factura pagada (PUE o complemento de pago): se acreditan puntos según la regla vigente, con clave de idempotencia por UUID de factura.

---

## 5. Modelo de datos

### 5.1 Dominios y tablas principales

**Catálogo**

- `distributors` — proveedor, credenciales de API, formato de feed, margen default, prioridad.
- `distributor_feeds` — configuración de la fuente (endpoint, CSV, XLSX, XML), mapeo de columnas JSONB, frecuencia, última corrida.
- `sync_runs` — bitácora de cada importación: filas leídas, creadas, actualizadas, rechazadas, duración, errores.
- `brands`, `categories` (árbol con `parent_id`).
- `products` — SKU canónico, marca, categoría, título, descripción, `specs JSONB`, GTIN, claves SAT (producto/servicio, unidad), garantía, `search_vector`.
- `product_offers` — una fila por distribuidor y SKU: costo, moneda, precio de lista, stock, sucursal, tiempo de entrega, `distributor_sku`, vigencia. Es la tabla que permite “el mismo producto a tres precios”.
- `warehouses` — **almacenes de los distribuidores** (sucursales y cedis): distribuidor dueño, código interno, `external_code` del sistema de origen, ciudad, estado, CP, hora límite, días de surtido, prioridad y si permite recolección en mostrador.
- `stock_levels` — existencias por almacén y oferta: `qty`, `reserved`, `safety_stock` y `available` calculada. Una fila por almacén y SKU.
- `price_lists` y `price_list_items` — lista pública, B2B por cliente, volumen (tiers), promociones.
- `product_media` — imágenes en R2, orden, alt, tipo (foto, ficha, video).
- `product_relations` — similares, complementos, compatibilidad (para el armado de *bundles*).
- `product_embeddings` — `vector(1536)`, modelo y versión, para el agente.

**Clientes y comercio**

- `accounts` — empresa o persona, `tenant_id` reservado para multi-marca futura.
- `users` — login, `password_hash` (argon2id), 2FA, rol, `account_id`.
- `addresses`, `fiscal_profiles` — RFC, razón social, régimen, uso de CFDI, constancia en R2.
- `carts`, `cart_items`.
- `orders`, `order_items` — precios congelados al momento de la compra, `offer_id` de origen.
- `order_deliveries` — destinos del pedido (1 a N): receptor, dirección congelada en JSONB, método (paquete, flete, recoger en sucursal), costo y tiempo estimado por destino.
- `delivery_lines` — reparto de cada línea entre destino y almacén de salida; la suma por línea debe igualar la cantidad pedida.
- `stock_reservations` — apartado de existencias por almacén mientras la orden vive (60 min), con liberación automática.
- `shipping_quotes` — opciones de paquetería y servicio cotizadas por destino, con la elegida marcada.
- `order_payment_allocations` — **el corazón del checkout de tres vías**: cuánto se pagó con puntos, cuánto con crédito y cuánto en línea, cada uno con su referencia.
- `payments`, `payment_intents`, `webhook_events` (idempotencia por `provider + event_id`).
- `invoices` (CFDI: UUID, serie, folio, PPD/PUE, XML en R2), `invoice_lines`, `credit_notes`, `payment_complements`.
- `returns`, `return_items`.
- `shipments` — un envío por almacén de distribuidor y destino: número `ENV-AAAA-NNNNNN-k`, quién surte (`distribuidor` o `iamet`), paquetería, guía en R2, bultos, peso, costo y estado.
- `purchase_orders`, `purchase_order_lines` — orden de compra al distribuidor dueño del almacén (`OC-AAAA-NNNNNN`), con folio de confirmación, fecha compromiso y estado; es el documento que dispara el surtido.
- `quotes`, `quote_items`, `quote_deliveries` — cotizaciones con folio, snapshot de precios y existencias, PDF en R2 con `pdf_sha256`, destinos y conversión a pedido.
- `saved_reports`, `report_exports` — filtros guardados por usuario y bitácora de exportaciones (formato, filas, archivo).

**Puntos**

- `points_accounts` — saldo disponible, saldo en tránsito, puntos por expirar.
- `points_ledger` — asientos inmutables con signo, `balance_after`, origen, expiración, idempotencia.
- `points_rules` — porcentaje por categoría/marca/cliente, tope de canje, vigencia, mínimos.
- `points_redemptions` — detalle del canje ligado a orden.

**Crédito**

- `credit_profiles` — KYC, RFC, documentos, score interno/externo, plazo (15/30/45 días), estado.
- `credit_limits` — histórico de cupos autorizados (nunca se actualiza en sitio: se versiona).
- `credit_movements` — cargo, pago, ajuste, reserva, liberación, con `order_id`/`invoice_id`.
- `credit_statements` — estados de cuenta mensuales en PDF.
- `dunning_events` — recordatorios y suspensiones.

**IA y operación**

- `ai_sessions`, `ai_messages`, `ai_tool_calls` (costo, latencia, herramienta, resultado).
- `audit_log` — quién, qué, antes/después, IP.
- `settings` — parámetros por entorno.

### 5.2 Reglas de integridad

- Dinero en `numeric(14,2)`, nunca `float`. Puntos en `integer`.
- `orders` guarda copia de precio, IVA y tipo de cambio del momento; los cambios posteriores del catálogo no la alteran.
- Toda operación que mueve saldo (puntos o cupo) ocurre dentro de una transacción `SERIALIZABLE` con bloqueo de la cuenta.
- `webhook_events` y `points_ledger.idempotency_key` son `UNIQUE`: un webhook repetido no duplica nada.
- Borrado lógico (`deleted_at`) en catálogo; prohibido el borrado físico de pedidos y facturas.
- `stock_levels.available` es columna generada (`qty − reserved − safety_stock`) y un `CHECK` impide reservar más de lo que existe.
- La suma de `delivery_lines.qty` por línea de pedido debe igualar `order_items.qty`; se valida en la transacción del checkout.
- Una cotización enviada conserva su `snapshot` y su `pdf_sha256`: si el catálogo cambia, el PDF sigue siendo válido hasta su vigencia.
- Cada envío corresponde a un almacén de un distribuidor y a su orden de compra: IAMET no tiene bodega propia ni consolida pedidos.

El DDL base está en `modelo-datos.sql` (58 tablas y 6 vistas); la prueba funcional del flujo multi-almacén, cotización y reportes está en `pruebas-v1.1.sql`.

---

## 6. Motor de puntos

### 6.1 Principios

1. **Libro mayor, no saldo editable.** El saldo es la suma del ledger; cualquier ajuste manual es un asiento con motivo y usuario.
2. **Se acredita con la factura pagada**, no con la orden. Una orden con crédito a 30 días no genera puntos hasta que se registra el pago (PUE o complemento de pago).
3. **Base de cálculo:** subtotal sin IVA, menos descuentos y menos devoluciones. No se generan puntos sobre IVA ni sobre envío.
4. **Tasa configurable** por categoría, marca, lista de precios o campaña (ej. 2 % general, 3 % en línea blanca, 0 % en licencias).
5. **Vigencia** de 12 meses, consumo FIFO (primero expira lo más antiguo).
6. **Canje** como medio de pago parcial, con tope (ej. 30 % del total) y mínimo de canje.

### 6.2 Ejemplo numérico

| Concepto | Valor |
|---|---|
| Subtotal sin IVA | $50,000.00 |
| Tasa de puntos | 2 % |
| Puntos acreditados | 1,000 pts |
| Valor del punto | $1.00 MXN |
| Compra posterior | $20,000.00 (IVA incluido) |
| Tope de canje (30 %) | $6,000.00 → 6,000 pts |
| Puntos disponibles | 1,000 → se aplican 1,000 |
| A pagar con crédito o en línea | $19,000.00 |

### 6.3 Ciclo de vida de un asiento

`earn` (factura pagada) → `redeem` (canje en checkout) → `reverse` (devolución o cancelación) → `expire` (job nocturno) → `adjust` (corrección autorizada).

La devolución genera asiento negativo **proporcional a lo efectivamente devuelto**; si el cliente ya gastó los puntos, el saldo puede quedar negativo y el sistema bloquea nuevos canjes hasta que se regularice, sin borrar el historial.

### 6.4 Reglas de negocio a definir con IAMET

- ¿Los puntos se acumulan sobre precio con descuento o sobre lista?
- ¿Aplican a clientes B2C, B2B o ambos?
- ¿El canje convive con meses sin intereses? (Recomendación: no, porque MSI es una promoción bancaria que absorbe el comercio.)
- ¿Vencen a 12 meses desde la emisión o al cierre de año?

---

## 7. Motor de crédito

### 7.1 Flujo de otorgamiento

1. **Solicitud:** el cliente B2B captura RFC, razón social, régimen, domicilio, contacto y sube constancia de situación fiscal, acta constitutiva e identificación del representante.
2. **Verificación:** validación del RFC con el SAT, revisión documental y, opcionalmente, consulta a buró (Círculo de Crédito o Buró de Crédito) con consentimiento firmado.
3. **Scoring interno:** antigüedad como cliente, volumen facturado, comportamiento de pago, sector, referencias comerciales. Fórmula configurable, versionada.
4. **Autorización:** cupo, plazo (15/30/45 días) y condiciones; queda registrado en `credit_limits` con vigencia.
5. **Operación:** cada pedido reserva cupo; cada factura lo consume; cada pago lo libera.

### 7.2 Fórmula del disponible

```
disponible = cupo_autorizado
           − facturas_abiertas (saldo insoluto)
           − reservas_de_pedidos_en_proceso (TTL 48 h)
           − ajustes (notas de crédito pendientes de aplicar)
```

La reserva se toma al confirmar el pedido con `SELECT ... FOR UPDATE` sobre `credit_profiles`; si no alcanza, el checkout ofrece la vía en línea como *fallback*.

### 7.3 Estados del perfil de crédito

`sin_solicitud` → `en_revision` → `aprobado` → `suspendido` (vencido > 15 días) → `bloqueado` (quiebra/incobrable) → `cancelado`.

La suspensión es automática por job diario; la reactivación requiere pago y autorización del área de crédito.

### 7.4 Cobranza

Recordatorios a −3, 0, +7, +15 y +30 días por correo y WhatsApp; estado de cuenta mensual en PDF; suspensión al día 15 de vencido; reporte de antigüedad de saldos (0–30, 31–60, 61–90, >90) en el panel.

---

## 8. Checkout de tres vías

### 8.1 Elegibilidad

| Vía | Condición | Límite |
|---|---|---|
| **Puntos** | Saldo ≥ mínimo y producto elegible | Tope % del total; sin MSI |
| **Crédito** | KYC aprobado, sin vencidos, disponible ≥ resto | Cupo y plazo del perfil |
| **En línea** | Siempre disponible | Tarjeta, SPEI, OXXO, MSI |

### 8.2 Combinaciones permitidas

- Puntos + en línea.
- Puntos + crédito.
- Solo crédito o solo en línea.
- No se permite crédito + en línea en la misma orden (complica la conciliación y el CFDI); si el cupo no alcanza, el sistema sugiere reducir el carrito o pagar todo en línea.

### 8.3 Flujo

![Flujo de pago](img/flujo-pago.png)

*Figura 2. Checkout de tres vías: puntos, crédito y pago en línea, con acreditación de puntos al confirmar el pago.*

### 8.4 Reglas técnicas

- **Idempotencia:** `Idempotency-Key` en la creación de la orden y de la intención de pago; `webhook_events` único por evento.
- **Máquina de estados de la orden:** `draft → pending_payment → paid | partially_paid → invoiced → fulfilled → closed | cancelled | refunded`. Las transiciones inválidas se rechazan en la capa de dominio, no en el frontend.
- **Expiración:** órdenes sin pago se cancelan a los 60 minutos y liberan puntos y cupo.
- **Conciliación:** job diario que compara movimientos de la pasarela contra `payments` y alerta diferencias.
- **Reembolsos:** devuelven primero la parte en línea, luego reintegran puntos y cupo; siempre con nota de crédito.

### 8.5 Entrega en varias direcciones

Un pedido puede entregarse en **una o varias direcciones** de la república. Cada destino es un paquete independiente con su propia guía, su costo de flete y su fecha estimada.

| Concepto | Regla |
|---|---|
| Destinos | De 1 a N por pedido (`order_deliveries`), cada uno con dirección congelada y receptor |
| Reparto | El cliente asigna piezas por destino o deja que el sistema proponga el reparto por disponibilidad |
| Costo | Se cotiza por destino (`shipping_quotes`) y se suma a `orders.shipping_total`; el envío gratis se evalúa por pedido |
| Recolección | Método `pickup`: sin flete, con almacén, horario y persona que recoge |
| Surtido | Cada envío nace de una orden de compra al distribuidor dueño del almacén (`purchase_orders`) |
| Guías | Un envío por almacén y destino (`shipments`); nunca se mezclan almacenes ni distribuidores en una misma guía |
| Avance | El cliente ve el estado por destino; el pedido pasa a `fulfilled` cuando todos están entregados |
| Factura | Una sola factura por pedido; el complemento Carta Porte solo aplica si IAMET transporta con medios propios |

**Ejemplo:** 5 laptops con destino a Tijuana (4 salen del almacén de Tijuana del Distribuidor Demo y 1 del cedis de Guadalajara de Tecnología del Bajío) y 1 laptop con destino a CDMX (sale de CDMX Sur, Demo) = 2 destinos, 3 órdenes de compra y 3 envíos. El cliente ve el desglose antes de pagar y recibe un rastreo por paquete.

---

## 9. Agente de IA

### 9.1 Casos de uso objetivo

| Consulta del cliente | Respuesta esperada |
|---|---|
| “Computadora core i9 con 126 GB en RAM” | Interpreta intención, busca en especificaciones (`cpu_family = i9`, `ram_gb ≥ 126`), muestra equipos en stock o la alternativa más cercana (128 GB) explicando la diferencia |
| “Compárame estas dos laptops” | Tabla comparativa con CPU, RAM, disco, pantalla, garantía, precio y stock por sucursal |
| “¿Qué me falta para montar mi oficina?” | *Bundle*: equipo + antivirus + Office + UPS + mochila, con compatibilidad y disponibilidad |
| “¿Cuánto crédito tengo?” | Consulta el cupo disponible real (solo del cliente autenticado) |
| “¿Cuántos puntos tengo y en qué los puedo usar?” | Saldo, expiración y productos elegibles |

### 9.2 Arquitectura del agente

- **Orquestación:** Vercel AI SDK con *tool calling* en bucle (máximo 6 iteraciones) y streaming al navegador.
- **Herramientas:** `search_catalog` (híbrida Meilisearch + pgvector), `get_product`, `get_stock`, `compare_products`, `recommend_bundle`, `get_credit_status`, `get_points_balance`, `add_to_cart` (requiere confirmación explícita), `create_quote`.
- **Memoria:** `ai_sessions`/`ai_messages` con resumen de conversación; el contexto se limita a los últimos turnos más el resumen.
- **Recuperación:** embeddings de título + descripción + especificaciones; reindexado cuando cambia el producto.
- **Modelo:** uno con buen *tool calling* y bajo costo por token para el 90 % del tráfico; escalado a un modelo mayor cuando la consulta es comparativa compleja. El proveedor y la clave se configuran por entorno.

### 9.3 Guardrails

1. **Precio y stock solo desde la base de datos.** El prompt prohíbe inventar cifras; si no hay dato, lo dice.
2. **Nunca promete crédito**: solo informa el cupo vigente y remite a solicitud.
3. **No ejecuta compras** sin confirmación del usuario en la UI.
4. **Aislamiento de datos:** las herramientas de cuenta reciben `account_id` del token, jamás del texto del usuario.
5. **Anti *prompt injection*:** el contenido del catálogo se trata como datos, no como instrucciones.
6. **Límites:** rate limit por sesión, tope de tokens por conversación y registro de costo en `ai_tool_calls`.
7. **Escalamiento:** “hablar con un asesor” abre ticket y comparte el resumen de la conversación.

### 9.4 Ejemplo de conversación

> **Cliente:** busco una PC con core i9 y 126 GB de RAM
> **Asistente:** Encontré 3 equipos que cumplen el procesador; ninguno tiene exactamente 126 GB, el más cercano es 128 GB (la RAM se instala en módulos de 8/16/32, por eso 126 GB no existe como configuración estándar). ¿Te muestro los 3 en stock en Tijuana o prefieres compararlos?
> **Cliente:** compáralos y dime qué UPS le queda
> **Asistente:** [tabla comparativa] … Para el equipo A (850 W) recomiendo UPS de 1500 VA; para el B (650 W), 1000 VA. Ambos con 4 tomas y regulador. ¿Los agrego al carrito?

### 9.5 Métricas

Búsquedas sin resultado, tasa de clic en resultados del asistente, conversión asistida, ticket promedio asistido vs. no asistido, costo por conversación y porcentaje de escalamientos.

---

## 10. Catálogo multi-distribuidor

### 10.1 Ingesta

| Fuente | Mecanismo | Frecuencia |
|---|---|---|
| API del distribuidor | Conector con paginación y *rate limit* | Cada 2–6 h |
| CSV/XLSX por FTP o correo | Descarga, validación de columnas, importación | Diaria |
| XML/EDI | Parser y mapeo | Diaria |
| Captura manual | Formulario admin | Bajo demanda |

Cada fuente tiene un **mapeo de columnas configurable** (JSONB) y un modo de validación: si faltan columnas obligatorias (SKU, precio, stock), la corrida falla completa y no deja el catálogo a medias.

### 10.2 Normalización y *matching*

1. Limpieza de títulos y unidades.
2. Identificación por GTIN/UPC; si no existe, por marca + número de parte normalizado; si tampoco, por similitud de título (umbral configurable) y revisión manual en cola.
3. Enriquecimiento: categoría, especificaciones parseadas a `specs` (CPU, RAM, disco, pantalla), claves SAT.
4. Publicación: un producto se publica cuando tiene al menos una oferta con precio y stock, imagen y categoría.

### 10.3 Reglas de precio

```
precio_publicado = max( costo × (1 + margen), precio_sugerido_distribuidor )
precio_cliente   = precio_lista_asignada (público | B2B | volumen)
```

El margen puede definirse por categoría, marca o distribuidor; toda modificación queda auditada. El sistema muestra el margen en el admin y bloquea la publicación si el precio queda por debajo del costo.

### 10.4 Inventario en almacenes de distribuidores

El stock vive en los **almacenes de los distribuidores** —sus sucursales, cedis y bodegas— repartidos por la república. IAMET no tiene bodega propia ni hace *picking*: vende el inventario del distribuidor y él lo surte. `warehouses` registra el distribuidor dueño, el código interno, el `external_code` con el que ese almacén existe en el sistema del distribuidor, ciudad, estado, CP, hora límite, días de surtido y prioridad.

`stock_levels` guarda una fila por almacén y oferta con tres números: piezas físicas (`qty`), apartadas (`reserved`) y mínimo de seguridad (`safety_stock`). Lo vendible es `available = qty − reserved − safety_stock`, calculado por la base.

| Regla | Detalle |
|---|---|
| Visibilidad | La ficha muestra “Tijuana 4 · Guadalajara 1 · CDMX Sur 1”, con el distribuidor y el total, igual que el cliente lo ve hoy en el portal del distribuidor |
| Frescura | El stock se actualiza en cada corrida de ingesta de ese distribuidor; si su feed deja de reportar, caduca a las 24 h y el producto pasa a “bajo pedido” |
| Venta | Nunca se vende stock negativo: la reserva bloquea la fila (`SELECT … FOR UPDATE`) y descuenta `reserved` mientras el distribuidor confirma |
| Sin desglose | Si el distribuidor solo publica un total, se registra en un almacén virtual suyo (`type = 'virtual'`) con su tiempo de entrega |
| Bajo pedido | Producto sin stock con reabasto comprometido: se muestra la fecha estimada (`replenishment_eta`) y se permite pedir |
| Recolección | Solo aparece si el distribuidor la permite (`supports_pickup`) y IAMET la habilita; se muestra su mostrador, dirección y horario |
| Surtido | Cada almacén pertenece a un solo distribuidor: su inventario, su guía y su costo de compra |

La vista `v_stock_available` entrega almacén, distribuidor, ciudad, estado, SKU y piezas disponibles; es la fuente de la ficha, del asistente de IA y de los reportes de inventario.

### 10.5 Asignación de almacén y órdenes de compra

Al confirmar el checkout, el motor reparte cada línea del pedido entre los almacenes de los distribuidores:

1. Filtra almacenes activos con `available >= cantidad` y calcula la distancia al destino (CP → zona).
2. Ordena por prioridad configurada: cercanía, costo de flete y compromiso de inventario (`warehouses.priority`).
3. Si ningún almacén cubre la línea completa, toma lo disponible en varios almacenes —de uno o varios distribuidores— y deja el faltante como reabasto o lo rechaza, según `inventory.allow_partial`.
4. Escribe `delivery_lines` y `stock_reservations` con vigencia de 60 minutos; al pagar se consumen, al expirar o cancelar se liberan.
5. Genera una **orden de compra por distribuidor y destino** (`purchase_orders`, folio `OC-AAAA-NNNNNN`) y la envía por su API, portal o correo.

**Ciclo de la orden de compra:**

| Estado | Qué significa |
|---|---|
| `sent` | Enviada al distribuidor con SKU, cantidades y dirección de entrega |
| `confirmed` | El distribuidor acepta y da fecha compromiso (`expected_ship_date`) |
| `partially_shipped` / `shipped` | Surte total o parcialmente; devuelve guía y paquetería |
| `received` | El cliente confirma la entrega y se cierra la evidencia |
| `rejected` | No tiene stock o no surte esa dirección: el motor reasigna a otro almacén o reembolsa esa parte |

**Reglas de operación:**

- Cada envío sale de un solo almacén; nunca se mezclan almacenes ni distribuidores en una misma guía.
- El distribuidor envía directo a la dirección del cliente (*drop-ship*); la guía puede ser suya o emitirse con la cuenta de IAMET (`shipments.shipped_by`).
- Si en la confirmación aparece un quiebre, el sistema reasigna a otro almacén con stock y avisa al cliente sin cambiar el precio.
- La hora límite y los días de surtido de cada almacén definen la promesa de entrega; después de la hora límite se promete el siguiente día hábil.
- El pedido se marca `fulfilled` solo cuando **todos** los destinos están entregados; el detalle se consulta por destino y por paquete.
- Un destino puede cancelarse sin cancelar el pedido, siempre que su orden de compra no haya salido; si ya salió, se gestiona como devolución.

**Ejemplo:** pedido de 5 laptops para Tijuana y 1 para CDMX. El almacén de Tijuana (Distribuidor Demo) solo tiene 4, así que se emiten dos órdenes de compra al destino Tijuana: 4 piezas a Demo (MXN 241,280) y 1 a Tecnología del Bajío desde su cedis de Guadalajara (MXN 60,320); la laptop de CDMX sale de CDMX Sur, Demo (MXN 60,320). Resultado: 2 destinos, 3 órdenes de compra y 3 envíos.

### 10.6 Imágenes

Descarga → conversión a WebP/AVIF en tres tamaños → subida a R2 (`ecom/{env}/products/{sku}/`) → registro en `product_media`. Nunca se sirven imágenes desde el VPS.

---

## 11. Cotizaciones y reportes

### 11.1 Cotización en PDF

El cotizador convierte cualquier carrito —o una selección armada por el vendedor— en un documento formal descargable, con los mismos precios y existencias que vio el cliente al momento de cotizar.

**Flujo:**

1. El cliente o vendedor arma la cotización y elige destinos (una o varias direcciones).
2. La API congela precios, descuentos, IVA, existencias por almacén y costo de flete en `quotes.snapshot`.
3. El *worker* genera el PDF, lo sube a R2 (`ecom/{env}/quotes/`) y guarda `pdf_url` y `pdf_sha256`.
4. El cliente lo descarga desde su cuenta o lo recibe por correo; el vendedor puede reenviarlo.
5. Al aceptarla, se convierte en pedido conservando los precios congelados y se liga `quotes.order_id`.

| Elemento | Definición |
|---|---|
| Folio | `COT-AAAA-000123`, consecutivo por año y ambiente |
| Vigencia | 15 días por defecto (`quote.validity_days`); vencida pasa a `expired` y no se convierte |
| Estados | `draft → sent → accepted | rejected | expired → converted` |
| Contenido | Datos fiscales del cliente, partidas (SKU, descripción, cantidad, precio, descuento, IVA), destinos con flete, condiciones de pago, vigencia y datos de contacto |
| Condiciones | Contado, crédito 30 días o mixto (puntos + saldo) |
| Permisos | El cliente B2B ve solo las suyas; el vendedor cotiza a nombre de cualquier cliente de su cartera |
| Cambio de precio | Si el catálogo cambió, la cotización conserva su precio; al convertir se advierte la diferencia y se pide confirmación |

La generación usa React-PDF dentro del *worker* (no bloquea la petición), con la misma tipografía y logo del portal; el PDF se puede descargar sin sesión mediante una URL firmada de 7 días.

### 11.2 Módulo de reportes

Cada perfil entra a “Reportes”, elige el reporte, aplica filtros y descarga. Los filtros son combinables y se guardan como favoritos por usuario.

| Reporte | Qué muestra | Filtros principales |
|---|---|---|
| Ventas | Importe, pedidos y ticket promedio | Mes/año, marca, categoría, cliente, vendedor, forma de pago |
| Pedidos | Estatus, destinos y cumplimiento | Fecha, estado, almacén, ciudad/estado destino |
| Compras | Órdenes de compra a distribuidores, confirmadas, surtidas y costo | Mes/año, distribuidor, almacén, estatus |
| Cotizaciones | Emitidas, aceptadas y convertidas | Fecha, vendedor, cliente, estatus |
| Puntos | Otorgados, canjeados y por expirar | Mes/año, cliente, tipo de movimiento |
| Crédito | Cupo usado, disponible y vencidos | Cliente, plazo, estatus del perfil |
| Inventario | Existencias por almacén y SKU | Almacén, marca, categoría, rango de piezas |
| Devoluciones | Motivo, monto y reingreso | Fecha, motivo, marca |

**Implementación:**

- Vistas SQL listas para filtrar: `v_sales_monthly`, `v_sales_by_brand`, `v_quotes_monthly`, `v_deliveries_by_state`, `v_stock_available`, `v_purchases_by_distributor`.
- Filtros de fecha por mes o año (`date_trunc`), marca, categoría, distribuidor, almacén y estatus.
- Exportación a CSV, XLSX y PDF desde el *worker*; el archivo se guarda en R2 con URL firmada y queda registrado en `report_exports`.
- `saved_reports` guarda filtros compartidos (“Ventas por marca 2026”) para que el equipo repita el mismo corte.
- Límite de 50 mil filas por exportación; arriba de eso se genera por lote y se avisa por correo.
- Alcance por rol: el cliente ve su cuenta; el vendedor, su cartera; el administrador, todo. Los reportes de crédito y puntos quedan auditados.

### 11.3 Reglas técnicas

- PDF y reportes se generan fuera de la petición HTTP (BullMQ), con reintentos y aviso de error.
- Nada se recalcula en memoria: todo sale de tablas y vistas, con el mismo criterio para pantalla y archivo.
- Los archivos viven en R2 con vigencia de 7 días; el registro en base de datos permanece para auditoría.

---

## 12. Seguridad y cumplimiento

- **Autenticación:** correo/contraseña con argon2id, verificación de correo, 2FA TOTP opcional para B2B, bloqueo progresivo y detección de contraseñas filtradas.
- **Sesiones:** JWT corto (15 min) + refresh rotativo en cookie `HttpOnly`, `Secure`, `SameSite=Lax`.
- **PCI:** el portal nunca recibe datos de tarjeta; se usan Checkout Bricks/hosted fields de la pasarela (alcance SAQ A).
- **LFPDPPP:** aviso de privacidad, consentimiento para buró de crédito, derecho de acceso/rectificación/cancelación/oposición y bitácora de tratamientos.
- **CFDI 4.0:** timbrado con PAC, complemento de pago para PPD, notas de crédito con relación al UUID original, XML y PDF en R2.
- **Aplicación:** CSP estricta, CSRF en formularios, rate limit por IP y usuario, validación Zod en cada borde, `helmet`, dependencias auditadas en CI.
- **Datos:** cifrado en tránsito (TLS 1.2+), secretos solo en `.env` del VPS (nunca en el repositorio), respaldos cifrados en R2.
- **Auditoría:** toda acción sobre cupo, precio, puntos y facturas registra usuario, IP y valores antes/después.

---

## 13. Despliegue en el VPS IONOS

### 13.1 Topología

```
Internet → global_nginx (443, TLS) → ecom_web_{env}:3000  (storefront)
                                   → ecom_api_{env}:4000  (/api)
                                        ├── global_postgres_db:5432 (base ecom_iamet)
                                        ├── ecom_redis_{env}:6379
                                        └── ecom_meili_{env}:7700
                        ecom_worker_{env} → Redis (colas) → Postgres / R2 / PAC / IA
```

### 13.2 Carpetas

```
/opt/apps/ecom-iamet/
├── staging/   git clone + .env.staging + deploy/ (Compose y scripts) + apps/ + packages/
└── prod/      git clone + .env.prod  + deploy/ (Compose y scripts) + apps/ + packages/
```

Cada entorno es un clon completo del repositorio: el `.env` privado queda en la raíz del clon y los archivos de referencia siguen en `deploy/` (`docker-compose.staging.yml`, `docker-compose.prod.yml`, `.env.staging.example`, `.env.prod.example`, `deploy.sh`, `migrate.sh`, `rollback.sh`, `nginx/ecom.iamet.mx.conf` y `README.md`). Los scripts resuelven la raíz a partir de su propia ubicación y Compose lee el `.env` con `env_file: ../.env.<entorno>`.

### 13.3 Requisitos previos en el VPS

1. `infra_network` existente y `global_nginx` conectado a ella.
2. `global_postgres_db` con la extensión `vector` disponible; si la imagen no la incluye, se cambia a `pgvector/pgvector:pg17` (mismo volumen) o se aplica el plan B descrito en el README.
3. Base y rol dedicados:

```sql
CREATE ROLE ecom_iamet LOGIN PASSWORD '***';
CREATE DATABASE ecom_iamet OWNER ecom_iamet;
\c ecom_iamet
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS unaccent;
```

4. DNS `ecom.iamet.mx` → IP del VPS y certificado TLS (el que ya usa `global_nginx`).
5. Bucket R2 `iamet-assets` con prefijo `ecom/` y CORS para el dominio.

### 13.4 Recursos estimados

| Recurso | Staging | Producción |
|---|---|---|
| vCPU | 2 | 4–8 |
| RAM | 4 GB | 8–16 GB |
| Disco | 40 GB | 80–160 GB SSD |
| PostgreSQL | Base compartida, 2–4 GB de RAM para el conjunto | Igual, con `shared_buffers` ajustado |

Meilisearch consume ~1 GB por cada 100 mil productos indexados; Redis, menos de 512 MB con `maxmemory` configurado.

### 13.5 CI/CD y respaldos

- **Pipeline:** GitHub Actions (ver 13.6) → lint, tipos, pruebas y build del workspace → construcción de las imágenes web y api con el Compose de staging → *push* a registro (GHCR o registro privado en el VPS) → `./deploy/deploy.sh staging` → pruebas → promoción a prod con aprobación.
- **Migraciones:** `./deploy/migrate.sh` ejecuta `prisma migrate deploy` dentro del contenedor API antes de levantar la nueva versión (mientras no exista `apps/api/prisma/schema.prisma`, se omite); si falla, `./deploy/rollback.sh` restaura la etiqueta anterior.
- **Respaldos:** `pg_dump` diario comprimido y cifrado a R2 (`backups/ecom/`), retención 30 días; prueba de restauración mensual documentada.
- **Monitoreo:** `/health` en API y web, Uptime Kuma, Sentry para errores, alertas a correo/WhatsApp.

### 13.6 Repositorio en GitHub

El código vive en el repositorio **`iamet-ecommerce`** de la cuenta de IAMET en GitHub (hoy público; puede volverse privado sin cambiar el flujo): un solo *pull request* puede tocar tienda, API, worker y despliegue sin sincronizar versiones entre repos.

```
iamet-ecommerce/
├── package.json · pnpm-workspace.yaml · pnpm-lock.yaml   ← workspace (F1)
├── apps/
│   ├── web/         Next.js 16 · storefront y admin
│   ├── api/         NestJS 12 · REST /api y dist/worker.js
│   └── worker/      BullMQ · catálogo, CFDI, PDF y reportes
├── packages/
│   ├── shared/      Reglas, tipos y esquemas Zod compartidos
│   └── ui/          Componentes del storefront (neumorfismo)
├── deploy/          Compose, Nginx y scripts de despliegue
├── docs/            Arquitectura, DDL y pruebas
└── .github/workflows/   ci.yml · deploy.yml
```

- **Ramas:** `main` protegida; el trabajo va en `feat/…`, `fix/…` y `chore/…` de vida corta.
- **Merge:** solo por *pull request* con una revisión aprobada y CI en verde, con *squash merge*.
- **Versionado:** etiquetas `v1.2.3`; staging despliega `main` y producción despliega una etiqueta.
- **CI:** `ci.yml` valida Compose y scripts con ShellCheck, corre `pnpm install --frozen-lockfile`, lint, tipos, pruebas y build de las tres apps, y construye las imágenes web y api con el Compose de staging verificando dentro de la imagen de la API que existan `dist/main.js` y `dist/worker.js`.
- **CD:** `deploy.yml` entra por SSH al VPS con etiqueta o aprobación manual, hace *checkout* del tag en `/opt/apps/ecom-iamet/<entorno>` y ejecuta `./deploy/deploy.sh <entorno>`.
- **Secretos:** viven en GitHub Environments (`staging`, `production`), nunca en el repositorio: `SSH_HOST`, `SSH_USER`, `SSH_KEY`, `R2_*`, `PAC_*`, `MP_*` y `OPENAI_API_KEY`.
- **Protecciones:** *branch protection*, `CODEOWNERS`, Dependabot y *secret scanning* activados.
- **Higiene:** `.env`, llaves y `node_modules` quedan fuera por `.gitignore`; el repositorio no contiene credenciales.

El primer *push* subió `deploy/`, `docs/` y los flujos; F1 agregó el workspace pnpm con `apps/web`, `apps/api` y `apps/worker`, los Dockerfiles con target `runner` y la corrección de rutas de los scripts, de modo que el equipo clona, configura el `.env` en la raíz del clon y levanta staging con `./deploy/deploy.sh staging`.

---

## 14. Fases de construcción

| Fase | Duración | Entregables |
|---|---|---|
| **F0 — Descubrimiento** | 1 sem | Accesos, catálogo muestra de 2 distribuidores, reglas de puntos y crédito firmadas, DNS/TLS, base y roles |
| **F1 — Catálogo y venta** | 3 sem | Ingesta, catálogo canónico, buscador, ficha con existencias por almacén, carrito, checkout en línea (Mercado Pago/Conekta), entrega multi-destino, pedidos, admin de catálogo |
| **F2 — Cuenta B2B y facturación** | 3 sem | Registro/aprobación de clientes, listas de precios, CFDI 4.0, complemento de pago, notas de crédito, cotizador con PDF |
| **F3 — Puntos y reportes** | 2 sem | Ledger, reglas, acreditación por factura pagada, canje en checkout, reportes con filtros y exportación |
| **F4 — Crédito** | 3 sem | KYC, scoring, cupos, reservas, estados de cuenta, cobranza y suspensiones |
| **F5 — Agente IA** | 3 sem | RAG, herramientas, comparativas, *bundles*, panel de métricas |
| **F6 — Endurecimiento y salida** | 2 sem | Pruebas de carga, seguridad, respaldos, runbook, go-live |

**Total estimado:** 17 semanas con un equipo de 4–5 personas (tech lead, backend, frontend, DevOps medio tiempo, QA/UX medio tiempo).

---

## 15. Riesgos y decisiones pendientes

| Riesgo | Impacto | Mitigación |
|---|---|---|
| Catálogos de distribuidores inconsistentes | Productos duplicados o mal clasificados | Validación estricta, cola de revisión manual, matching por GTIN |
| `global_postgres_db` sin `pgvector` | Bloquea búsqueda semántica | Verificación previa; cambio de imagen o plan B con `float4[]` |
| Reglas de puntos/crédito no definidas | Retrabajo en F3/F4 | Taller de definición en F0 con áreas comercial y crédito |
| Bajo volumen de datos para scoring | Cupos mal asignados | Iniciar con reglas conservadoras y revisión manual |
| Costo de IA | Margen erosionado | Modelo económico por defecto, caché de respuestas frecuentes, tope por sesión |
| Dependencia de un solo PAC/pasarela | Interrupción de facturación/cobro | Interfaz de proveedor y segundo PAC configurado |
| Stock repartido en almacenes sin visibilidad en tiempo real | Vender lo que no existe | Reserva transaccional, caducidad del stock a 24 h, reasignación automática y alerta de quiebre |
| Cotización con precios vencidos | Reclamo del cliente | Snapshot con vigencia, `pdf_sha256` y confirmación al convertir |
| Envíos divididos sin control | Cliente sin visibilidad de sus paquetes | Estado por destino y guía por almacén desde el portal |
| El distribuidor rechaza la orden o surte parcial | Pedido incompleto o cancelado | Reasignación automática a otro almacén, reembolso de la parte no surtida y aviso al cliente |

**Decisiones que necesito de ustedes para arrancar:**

1. Pasarela principal (Mercado Pago, Conekta o ambas) y si habrá meses sin intereses.
2. PAC para CFDI 4.0 (Facturama, SW Sapien o Finkok).
3. Proveedor de IA y clave de API (OpenAI, Anthropic o modelo local).
4. Distribuidores iniciales y formato de sus catálogos.
5. Reglas de puntos (tasa, base, vigencia, tope de canje) y de crédito (plazo, cupo inicial, buró sí/no).
6. Acceso SSH al VPS para desplegar staging.
7. Distribuidores y almacenes que entran, cómo se obtiene su stock (API, CSV o portal) y qué prioridad tiene cada uno.
8. Vigencia de las cotizaciones y quién puede emitirlas (solo vendedores o también el cliente).

---

## Anexos

- `modelo-datos.sql` — DDL base del modelo.
- `pruebas-v1.1.sql` — prueba funcional de multi-almacén, entrega multi-destino, cotización y reportes.
- `deploy/` — Compose, variables de entorno, scripts y configuración de `global_nginx`.
- `diagramas/` — Fuentes Graphviz (`.dot`) y D2 (`.d2`) de las figuras.
