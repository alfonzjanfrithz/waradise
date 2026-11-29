# AGENTS.md

Waradise is an online store. Application code lives in the `store/` pnpm workspace. Before changing Medusa backend or Next.js storefront code, read [`store/AGENTS.md`](store/AGENTS.md). That file is the source of truth for Medusa commands, conventions, and off-limits paths.

## Layout

```text
.
├── compose.yml                 # PostgreSQL 16 for local development
├── scripts/dev.sh              # Idempotent bootstrap (Postgres, env, install, migrate)
├── AGENTS.md                   # This file
└── store/                      # pnpm workspace (Turborepo)
    ├── apps/backend/           # Medusa v2 server and admin (@dtc/backend)
    ├── apps/storefront/        # Next.js storefront (@dtc/storefront)
    ├── package.json            # packageManager and engines
    └── AGENTS.md               # Medusa-specific agent guide
```

- Backend admin: `http://localhost:9000/app`
- Backend health: `http://localhost:9000/health`
- Storefront: `http://localhost:8000` (Malaysia region at `http://localhost:8000/my`)

## Prerequisites

- Node.js `>=22.23.4` (`engines` in `store/package.json`)
- pnpm `10.33.4` (`packageManager` in `store/package.json`). Do not add another lockfile.
- Docker Compose or Podman Compose, or a local PostgreSQL 16 already listening on `127.0.0.1:5432`

Activate the pinned pnpm with Corepack when it is not already on `PATH`:

```bash
corepack enable
corepack prepare pnpm@10.33.4 --activate
```

## Bootstrap and development

From the repository root:

```bash
./scripts/dev.sh --setup-only   # Postgres, env files, pnpm install, medusa db:migrate
./scripts/dev.sh                # same setup, then pnpm dev in store/
```

`scripts/dev.sh` is idempotent. It reuses Postgres when `127.0.0.1:5432` is already accepting connections, and otherwise starts the `postgres` service in `compose.yml`. It creates `store/apps/backend/.env` and `store/apps/storefront/.env.local` only when those files are missing, and generates `JWT_SECRET` and `COOKIE_SECRET` for a new backend env file.

After the first backend start, copy the publishable API key from Medusa Admin (**Settings > Publishable API Keys**) into `NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY` in `store/apps/storefront/.env.local`. Syncing that key automatically is intentionally out of scope.

Run one app from `store/` when you do not want both:

```bash
cd store
pnpm backend:dev
pnpm storefront:dev
```

## Verification

Run from `store/`:

```bash
pnpm lint
pnpm build
pnpm --filter @dtc/backend test:unit
```

GitHub Actions (`.github/workflows/ci.yml`) runs those as separate `lint`, `build`, and `unit-test` jobs. HTTP and module integration tests need a live database and are not part of CI yet.

## Workflow

- New work should use the Task issue form in `.github/ISSUE_TEMPLATE/task.yml` (Goal, Plan, Acceptance Criteria, Out of Scope).
- Do not commit `store/apps/backend/.env` or `store/apps/storefront/.env.local`, and do not print secret values from those files.
