# Waradise

Online store built with [Medusa](https://medusajs.com) v2 (TypeScript) as the open-source commerce backend (product catalog, cart, checkout, and admin API) and a Next.js storefront in front of it.

## Project layout

- `store/apps/backend` — Medusa v2 server and admin dashboard (`http://localhost:9000/app`)
- `store/apps/storefront` — Next.js starter storefront (`http://localhost:8000`)
- `compose.yml` — PostgreSQL 16 for local development (Docker Compose and Podman Compose)
- `scripts/dev.sh` — idempotent bootstrap for Fedora and Cloud Agents

Agent instructions live in [`AGENTS.md`](AGENTS.md). Medusa-specific guidance is in [`store/AGENTS.md`](store/AGENTS.md).

## Prerequisites

- Node.js `>=22.23.4`
- pnpm `10.33.4` (Corepack: `corepack enable && corepack prepare pnpm@10.33.4 --activate`)
- Docker Compose or Podman Compose, or a local PostgreSQL 16 listening on port `5432`

## Local setup

From the repository root:

```bash
./scripts/dev.sh --setup-only
```

The script is safe to run more than once. It will:

1. Use PostgreSQL if it is already accepting connections on `127.0.0.1:5432`. Otherwise it starts the `postgres` service from `compose.yml` with `docker compose`, `podman compose`, or `podman-compose`.
2. Copy `store/apps/backend/.env.template` to `.env` and `store/apps/storefront/.env.template` to `.env.local` when those files are missing. A new backend env file gets generated `JWT_SECRET` and `COOKIE_SECRET` values.
3. Install workspace dependencies with `pnpm install` in `store/`.
4. Run `medusa db:migrate` (this seeds the default `MYR` currency, `Malaysia` region, and starter data).

Create an admin user from `store/apps/backend`, then return to the repository root:

```bash
cd store/apps/backend
pnpm exec medusa user -e admin@example.com -p supersecret
cd ../../..
```

Start the backend and storefront together from the repository root:

```bash
./scripts/dev.sh
```

Or, from the repository root, start them in `store/` after setup:

```bash
cd store
pnpm dev
```

The admin dashboard is at `http://localhost:9000/app`. The storefront is at `http://localhost:8000` (Malaysia region at `http://localhost:8000/my`).

After the backend is running, copy the publishable API key from Medusa Admin (**Settings > Publishable API Keys**) into `NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY` in `store/apps/storefront/.env.local`.

To start only the database, from the repository root:

```bash
docker compose up -d
# or, on Fedora with Podman:
podman compose up -d
```

`compose.yml` publishes PostgreSQL 16 on port `5432` (`medusa_store`, user `postgres`, password `postgres`) with a healthcheck and a persistent volume. These credentials are for local development.

## Verification

From `store/`:

```bash
pnpm lint
pnpm build
pnpm --filter @dtc/backend test:unit
```

Pull requests run the same checks as separate jobs in [`.github/workflows/ci.yml`](.github/workflows/ci.yml).
