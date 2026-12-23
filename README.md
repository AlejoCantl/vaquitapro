# VaquitaPro — Finanzas Grupales (Flutter + SOLID + SQLite + Neon PostgreSQL)

Aplicación móvil Android construida 100 % desde el móvil con **Clean Architecture**, principios **SOLID**, persistencia local **SQLite offline-first** y API REST ligera lista para **Neon Serverless PostgreSQL**.

## Estructura del proyecto

- `mobile/` — Aplicación Flutter 3.50 + Dart 3.14 (Android `.apk` firmado):
  - `lib/domain/` — Capa pura (cero imports de Flutter, SQLite ni HTTP):
    - `entities/models.dart`: Entidades inmutables con montos en unidades enteras mínimas.
    - `strategies/split_strategy.dart` (**O — Open/Closed**): `EqualSplitStrategy`, `PercentageSplitStrategy`, `ExactAmountSplitStrategy` + `SplitStrategyRegistry`.
    - `services/debt_simplifier.dart` (**S — Single Responsibility**): Algoritmo de simplificación mínima de deudas.
    - `repositories/contracts.dart` (**I — Interface Segregation** & **D — Dependency Inversion**): `GroupReader`, `GroupWriter`, `ExpenseReader`, `ExpenseWriter`, `SyncGateway`.
    - `usecases/vaquita_usecases.dart`: Casos de uso desacoplados.
  - `lib/data/` (**L — Liskov Substitution**):
    - `local/`: `SqliteVaquitaRepository` transaccional sobre `sqflite`.
    - `memory/`: `InMemoryVaquitaStore` intercambiable en tests.
    - `remote/`: `NeonApiSyncGateway` (HTTP REST hacia la API Neon).
  - `lib/core/di/service_locator.dart` (**D — Composition Root**).
  - `lib/presentation/`: Pantallas Material 3 (`HomeScreen`, `GroupDetailScreen`, `AddExpenseScreen`, `SyncSettingsScreen`).
- `backend/` — API REST ligera en Node.js 22 + TypeScript para **Neon PostgreSQL**:
  - `db/schema.sql`: Esquema PostgreSQL con claves foráneas, restricciones y índices.
  - `src/repositories/neon_postgres_repository.ts`: Repositorio transaccional sobre `pg` (compatible con `sslmode=require` de Neon).
  - `Dockerfile`: Listo para desplegar gratis (Cloud Run, Render, Fly.io).

## Conectar tu base de datos Neon PostgreSQL (Gratis, sin tarjeta)

1. Crea un proyecto gratuito en Neon y copia tu `DATABASE_URL` (`postgresql://...?sslmode=require`).
2. Ejecuta o despliega `backend/` con la variable `DATABASE_URL` configurada (el servidor aplica `db/schema.sql` automáticamente al arrancar).
3. En la app móvil **VaquitaPro**, toca el ícono de nube en la esquina superior derecha, pega la URL de tu API y usa **Probar /health**, **Subir a Neon** o **Descargar**.
