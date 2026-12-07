# Tero - Aplicación de ejemplo

Tero es una tienda en línea basada en microservicios. Permite explorar un catálogo de productos por categoría, gestionar un carrito de compras, realizar el checkout y consultar órdenes. Incluye un panel de administración para gestionar productos y ver órdenes.

> Los nombres técnicos (servicios `catalog`, `carts`, `orders`, `checkout`, variables `RETAIL_*`, usuario de base de datos `retail_user`) se mantienen tal como los dejó el equipo de desarrollo original.

## Requisitos previos

- [Docker](https://docs.docker.com/get-docker/) 24+
- [Docker Compose](https://docs.docker.com/compose/install/) v2.20+

## Inicio rápido

Las credenciales no están versionadas. Antes de levantar el stack, crear el
archivo local `.env` a partir de la plantilla y completar los valores:

```bash
cp .env.example .env
# editar .env: POSTGRES_PASSWORD, ADMIN_USERNAME, ADMIN_PASSWORD, ADMIN_JWT_SECRET
docker compose up --build
```

Si falta alguna variable obligatoria, Compose aborta con un mensaje explícito
en lugar de arrancar con credenciales por defecto.

| Servicio | URL                   |
|----------|-----------------------|
| Tienda   | http://localhost:8080 |
| Admin    | http://localhost:8081 |

Las credenciales del Admin son las definidas en `.env`. La base de datos y Redis
**no** se publican en la máquina anfitriona: solo son accesibles desde la red
interna de Compose.

## Comandos útiles

```bash
# Detener los servicios
docker compose down

# Detener y eliminar volúmenes (resetear base de datos)
docker compose down -v

# Reconstruir un servicio específico
docker compose up --build <servicio>

# Ver logs de un servicio
docker compose logs -f <servicio>
```

## CI, seguridad y registry

En cada Pull Request a `main`, GitHub Actions construye y prueba los servicios,
ejecuta Semgrep, analiza dependencias con Trivy, busca secretos con Gitleaks y
escanea las imágenes de contenedor. Los detalles y umbrales están en
[`docs/security.md`](docs/security.md), [`docs/quality.md`](docs/quality.md) y
[`docs/testing.md`](docs/testing.md).

Después de integrar en `main`, el pipeline reconstruye y escanea las seis
imágenes. Si todos los checks pasan, las publica en GHCR con el SHA completo
del commit como tag. La configuración está en
`.github/workflows/build.yml`; el job de publicación necesita `packages: write`
para su `GITHUB_TOKEN`.

---

## Infraestructura en AWS

La solución se despliega en **ECS Fargate** con Terraform, en tres ambientes
(`dev`, `test`, `prod`) que comparten los mismos módulos y cambian solo el CIDR
y el archivo de variables.

```
Internet → ALB público :80   → ui
         → ALB público :8081 → admin

ui → ALB interno → catalog :8082 / carts :8083 / orders :8084 / checkout :8085
                     │
                     ├─ RDS PostgreSQL 16 (no pública)
                     └─ ElastiCache Redis
```

- **Estado remoto** en S3, cifrado y con lock por archivo.
- **Secretos** en Secrets Manager; ninguna credencial en `.env`, `.tfvars` ni en
  el repositorio.
- **Descubrimiento** con un ALB interno y ElastiCache porque AWS Academy bloquea
  Cloud Map ([ADR 0004](docs/adr/0004-sin-cloud-map.md)).
- **Verificación** con `./infra/scripts/smoke-test.sh dev`, que recorre la
  tienda, el panel, el catálogo, el carrito, el checkout y las órdenes.

El procedimiento completo, las variables, los outputs, la operación y la deuda
técnica están en [`infra/README.md`](infra/README.md). Para reproducir el
despliegue desde cero, seguí [`infra/guia-despliegue.md`](infra/guia-despliegue.md).

---

## Arquitectura de microservicios

```
          ┌──────────────────────────────────────────────────┐
          │               Usuario / Navegador                │
          └────────────────────────┬─────────────────────────┘
                                   │ HTTP
          ┌────────────────────────▼─────────────────────────┐
          │                   UI  :8080                      │
          │            Node.js 22 / Express                  │
          └───────┬──────────┬──────────┬────────────┬───────┘
                  │          │          │            │  HTTP (proxy)
        ┌─────────▼────┐ ┌───▼─────┐ ┌──▼────────┐ ┌▼──────────┐
        │   Catalog    │ │  Cart   │ │ Checkout  │ │  Orders   │
        │    :8080     │ │  :8080  │ │  :8080    │ │  :8080    │
        │  Go / Gin    │ │ Python  │ │ NestJS/TS │ │ Go / Gin  │
        └──────┬───────┘ └────┬────┘ └─────┬─────┘ └─────┬─────┘
               │              │            │  HTTP        │
               │              │            └─────────────►│
               │              │     ┌───────────────┐     │
               │              │     │    Redis 7    │◄────┤
               │              │     └───────────────┘     │
               └──────────────┴───────────────────────────┘
                                          │
        ┌─────────────────────────────────▼──────────────────────┐
        │                      PostgreSQL 16                     │
        │          catalogdb     │    cartdb    │    orders      │
        └────────────────────────────────────────────────────────┘

          ┌──────────────────────────────────────────────────┐
          │                  Admin  :8081                    │
          │            Node.js 22 / Express                  │
          └────────────────────────┬─────────────────────────┘
                                   │ SQL directo
          ┌────────────────────────▼─────────────────────────┐
          │                  PostgreSQL 16                   │
          └──────────────────────────────────────────────────┘
```

### Flujo de comunicación

| Origen     | Destino    | Protocolo | Descripción                              |
|------------|------------|-----------|------------------------------------------|
| UI         | Catalog    | HTTP REST | Listar y consultar productos             |
| UI         | Cart       | HTTP REST | Agregar, quitar y consultar carrito      |
| UI         | Checkout   | HTTP REST | Iniciar y confirmar el proceso de pago   |
| UI         | Orders     | HTTP REST | Consultar historial de órdenes           |
| Checkout   | Orders     | HTTP REST | Crear orden al confirmar checkout        |
| Checkout   | Redis      | TCP       | Persistencia de sesión de checkout       |
| Catalog    | PostgreSQL | TCP       | Base de datos `catalogdb`                |
| Cart       | PostgreSQL | TCP       | Base de datos `cartdb`                   |
| Orders     | PostgreSQL | TCP       | Base de datos `orders`                   |
| Admin      | PostgreSQL | TCP       | Acceso directo a todas las bases         |

---

## Tecnologías por servicio

| Servicio     | Lenguaje       | Framework        | Runtime         | Persistencia      | Puerto externo |
|--------------|----------------|------------------|-----------------|-------------------|----------------|
| **ui**       | TypeScript     | Express          | Node.js 22      | —                 | 8080           |
| **catalog**  | Go 1.26        | Gin + GORM       | Alpine Linux    | PostgreSQL        | —              |
| **cart**     | Python 3.12    | FastAPI          | Alpine Linux    | PostgreSQL        | —              |
| **checkout** | TypeScript     | NestJS           | Node.js 22      | Redis             | —              |
| **orders**   | Go 1.26        | Gin + GORM       | Alpine Linux    | PostgreSQL        | —              |
| **admin**    | TypeScript     | Express          | Node.js 22      | PostgreSQL        | 8081           |
| **db**       | —              | PostgreSQL 16    | —               | —                 | —              |
| **redis**    | —              | Redis 7          | Alpine Linux    | —                 | —              |

### Dependencias clave

| Servicio     | Dependencias destacadas                                               |
|--------------|-----------------------------------------------------------------------|
| **catalog**  | `gin-gonic/gin`, `gorm`, `go-gorm/postgres`, OpenTelemetry           |
| **cart**     | `FastAPI`, `Uvicorn`, `Pydantic`, `psycopg2`, Prometheus client       |
| **checkout** | `NestJS`, `ioredis`, `class-validator`, OpenTelemetry                 |
| **orders**   | `gin-gonic/gin`, `gorm`, `go-gorm/postgres`, Prometheus              |
| **ui**       | `express`, `http-proxy-middleware`                                    |
| **admin**    | `express`, `pg`, `jsonwebtoken`, `cookie-parser`                      |

---

## Variables de entorno

### UI
| Variable                        | Descripción                  | Default               |
|---------------------------------|------------------------------|-----------------------|
| `RETAIL_UI_ENDPOINTS_CATALOG`   | URL del servicio catalog     | `http://catalog:8080` |
| `RETAIL_UI_ENDPOINTS_CARTS`     | URL del servicio cart        | `http://carts:8080`   |
| `RETAIL_UI_ENDPOINTS_CHECKOUT`  | URL del servicio checkout    | `http://checkout:8080`|
| `RETAIL_UI_ENDPOINTS_ORDERS`    | URL del servicio orders      | `http://orders:8080`  |

### Catalog / Orders / Cart
| Variable                               | Descripción           | Default          |
|----------------------------------------|-----------------------|------------------|
| `RETAIL_CATALOG_PERSISTENCE_PROVIDER`  | Tipo de persistencia  | `postgres`       |
| `RETAIL_CATALOG_PERSISTENCE_ENDPOINT`  | Host:Puerto de la DB  | `db:5432`        |
| `POSTGRES_PASSWORD`                    | Contraseña PostgreSQL | **obligatoria** (`.env`) |

### Checkout
| Variable                                   | Descripción              | Default               |
|--------------------------------------------|--------------------------|------------------------|
| `RETAIL_CHECKOUT_PERSISTENCE_PROVIDER`     | Tipo de persistencia     | `redis`               |
| `RETAIL_CHECKOUT_PERSISTENCE_REDIS_URL`    | URL de Redis             | `redis://redis:6379`  |
| `RETAIL_CHECKOUT_ENDPOINTS_ORDERS`         | URL del servicio orders  | `http://orders:8080`  |

### Admin
| Variable            | Descripción                | Default                   |
|---------------------|----------------------------|---------------------------|
| `ADMIN_USERNAME`    | Usuario administrador      | **obligatoria** (`.env`)  |
| `ADMIN_PASSWORD`    | Contraseña administrador   | **obligatoria** (`.env`)  |
| `ADMIN_JWT_SECRET`  | Secreto para tokens JWT (mín. 32 caracteres) | **obligatoria** (`.env`) |

---

## Estructura del repositorio

```
.
├── src/                    # Los seis microservicios
│   ├── catalog/            # Go - Catálogo de productos
│   ├── cart/               # Python - Carrito de compras
│   ├── checkout/           # TypeScript/NestJS - Proceso de pago
│   ├── orders/             # Go - Gestión de órdenes
│   ├── ui/                 # TypeScript/Express - Frontend
│   └── admin/              # TypeScript/Express - Panel de administración
├── tests/postman/          # Colección de pruebas de API (Newman)
├── .github/                # Workflows y scripts de CI
├── docs/                   # ADRs, guías y evidencias
├── infra/                  # Terraform de los tres ambientes y scripts
├── docker-compose.yml
└── init-db.sql
```

---

## Decisiones de diseño

Las decisiones relevantes se documentan como ADRs en [`docs/adr/`](docs/adr/):

- [ADR 0001 — Secretos fuera del repositorio](docs/adr/0001-secretos-fuera-del-repositorio.md)
- [ADR 0002 — Un solo repositorio para aplicación, pipelines e infraestructura](docs/adr/0002-monorepo.md)
- [ADR 0003 — CloudWatch como plataforma única de observabilidad](docs/adr/0003-cloudwatch.md)
- [ADR 0004 — Descubrimiento sin Cloud Map: ALB interno y ElastiCache](docs/adr/0004-sin-cloud-map.md)
- [ADR 0005 — Autenticación OIDC para despliegues desde GitHub Actions](docs/adr/0005-autenticacion-oidc-para-despliegues.md)

La declaración de uso de IA está disponible en
[`docs/declaracion-uso-ia.md`](docs/declaracion-uso-ia.md).

Las lecciones aprendidas están documentadas en
[`docs/lecciones-aprendidas.md`](docs/lecciones-aprendidas.md).

Los diagramas requeridos para la entrega están en [`docs/diagramas/`](docs/diagramas/):

- [Arquitectura general](docs/diagramas/arquitectura.md)
- [Pipeline CI/CD](docs/diagramas/pipeline-cicd.md)
- [Estrategia Git](docs/diagramas/estrategia-git.md)

El análisis estático de código y su umbral de calidad se describen en
[`docs/quality.md`](docs/quality.md). Las pruebas funcionales de API se explican
en [`docs/testing.md`](docs/testing.md).
