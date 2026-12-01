#!/usr/bin/env bash
# Bootstrap Waradise for local development and Cloud Agents.
# Idempotent: existing env files and a running Postgres are left in place.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STORE="${ROOT}/store"
COMPOSE_FILE="${ROOT}/compose.yml"
BACKEND_ENV="${STORE}/apps/backend/.env"
BACKEND_TEMPLATE="${STORE}/apps/backend/.env.template"
STOREFRONT_ENV="${STORE}/apps/storefront/.env.local"
STOREFRONT_TEMPLATE="${STORE}/apps/storefront/.env.template"

SETUP_ONLY=0
COMPOSE=()

usage() {
  cat <<'EOF'
Usage: scripts/dev.sh [--setup-only]

Starts PostgreSQL when needed, creates missing env files, installs
dependencies, and runs Medusa migrations.

  --setup-only   Stop after bootstrap (do not start dev servers).
                 Use this in Cloud Agents and CI-like environments.

Without flags, the script runs `pnpm dev` in store/ after setup.
EOF
}

log() {
  printf '%s\n' "$*"
}

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

require_node() {
  command -v node >/dev/null 2>&1 || die "Node.js >=22.23.4 is required."
  node <<'EOF'
const [major, minor, patch] = process.versions.node.split(".").map(Number)
const ok =
  major > 22 ||
  (major === 22 && (minor > 23 || (minor === 23 && patch >= 4)))
if (!ok) {
  console.error(`Node.js >=22.23.4 is required (found ${process.versions.node}).`)
  process.exit(1)
}
EOF
}

ensure_pnpm() {
  if command -v pnpm >/dev/null 2>&1; then
    log "Using pnpm $(pnpm --version)."
    return
  fi
  command -v corepack >/dev/null 2>&1 || die "pnpm 10.33.4 is required (or corepack to activate it)."
  log "Activating pnpm@10.33.4 with corepack."
  corepack enable
  corepack prepare pnpm@10.33.4 --activate
  command -v pnpm >/dev/null 2>&1 || die "Failed to activate pnpm."
}

host_postgres_reachable() {
  if command -v pg_isready >/dev/null 2>&1; then
    pg_isready -h 127.0.0.1 -p 5432 >/dev/null 2>&1
    return
  fi
  if command -v timeout >/dev/null 2>&1; then
    timeout 1 bash -c 'echo > /dev/tcp/127.0.0.1/5432' >/dev/null 2>&1
    return
  fi
  return 1
}

detect_compose() {
  if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
    COMPOSE=(docker compose -f "${COMPOSE_FILE}")
    return 0
  fi
  if command -v podman >/dev/null 2>&1 && podman compose version >/dev/null 2>&1; then
    COMPOSE=(podman compose -f "${COMPOSE_FILE}")
    return 0
  fi
  if command -v podman-compose >/dev/null 2>&1; then
    COMPOSE=(podman-compose -f "${COMPOSE_FILE}")
    return 0
  fi
  return 1
}

ensure_database() {
  if ! command -v psql >/dev/null 2>&1; then
    log "psql is not installed; expecting database medusa_store to already exist."
    return
  fi

  if PGPASSWORD=postgres psql -h 127.0.0.1 -p 5432 -U postgres -d medusa_store -c "SELECT 1" >/dev/null 2>&1; then
    log "Database medusa_store is reachable."
    return
  fi

  log "Creating database medusa_store."
  if ! PGPASSWORD=postgres psql -h 127.0.0.1 -p 5432 -U postgres -d postgres -v ON_ERROR_STOP=1 -c "CREATE DATABASE medusa_store" >/dev/null; then
    die "Could not create medusa_store. PostgreSQL on 127.0.0.1:5432 must accept user postgres with password postgres (see store/apps/backend/.env.template)."
  fi
}

ensure_postgres() {
  if host_postgres_reachable; then
    log "PostgreSQL is already accepting connections on 127.0.0.1:5432."
    ensure_database
    return
  fi

  if ! detect_compose; then
    die "PostgreSQL is not running on 127.0.0.1:5432, and neither 'docker compose' nor 'podman compose' is available."
  fi

  log "Starting PostgreSQL 16 with: ${COMPOSE[*]} up -d postgres"
  "${COMPOSE[@]}" up -d postgres

  log "Waiting for PostgreSQL to become healthy."
  local attempt
  for attempt in $(seq 1 40); do
    if "${COMPOSE[@]}" exec -T postgres pg_isready -U postgres -d medusa_store >/dev/null 2>&1 && host_postgres_reachable; then
      log "PostgreSQL is healthy."
      ensure_database
      return
    fi
    sleep 2
  done

  "${COMPOSE[@]}" ps >&2 || true
  die "PostgreSQL did not become healthy in time."
}

ensure_env_files() {
  if [[ -f "${BACKEND_ENV}" ]]; then
    log "Leaving existing backend env file unchanged."
  else
    [[ -f "${BACKEND_TEMPLATE}" ]] || die "Missing ${BACKEND_TEMPLATE}."
    local jwt_secret cookie_secret backend_env_tmp
    jwt_secret="$(node -e "process.stdout.write(require('crypto').randomBytes(32).toString('hex'))")"
    cookie_secret="$(node -e "process.stdout.write(require('crypto').randomBytes(32).toString('hex'))")"
    # Write beside the destination so the final rename stays on one filesystem.
    # A failed replacement must not leave ${BACKEND_ENV} in place, or the next
    # run treats the placeholder secrets as finished.
    backend_env_tmp="$(mktemp "${BACKEND_ENV}.XXXXXX")"
    cleanup_backend_env_tmp() {
      rm -f "${backend_env_tmp}"
    }
    if ! cp "${BACKEND_TEMPLATE}" "${backend_env_tmp}"; then
      cleanup_backend_env_tmp
      die "Failed to copy ${BACKEND_TEMPLATE}."
    fi
    if ! sed -i \
      -e "s/^JWT_SECRET=replace-with-random-secret$/JWT_SECRET=${jwt_secret}/" \
      -e "s/^COOKIE_SECRET=replace-with-random-secret$/COOKIE_SECRET=${cookie_secret}/" \
      "${backend_env_tmp}"; then
      cleanup_backend_env_tmp
      die "Failed to replace placeholder secrets in the backend env file."
    fi
    if grep -q '^JWT_SECRET=replace-with-random-secret$' "${backend_env_tmp}" \
      || grep -q '^COOKIE_SECRET=replace-with-random-secret$' "${backend_env_tmp}"; then
      cleanup_backend_env_tmp
      die "Failed to replace placeholder secrets in the backend env file."
    fi
    if ! mv "${backend_env_tmp}" "${BACKEND_ENV}"; then
      cleanup_backend_env_tmp
      die "Failed to install the backend env file."
    fi
    log "Created backend env file with generated JWT_SECRET and COOKIE_SECRET."
  fi

  if [[ -f "${STOREFRONT_ENV}" ]]; then
    log "Leaving existing storefront env file unchanged."
  else
    [[ -f "${STOREFRONT_TEMPLATE}" ]] || die "Missing ${STOREFRONT_TEMPLATE}."
    cp "${STOREFRONT_TEMPLATE}" "${STOREFRONT_ENV}"
    log "Created storefront env file. Set NEXT_PUBLIC_MEDUSA_PUBLISHABLE_KEY after the first backend start."
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --setup-only)
      SETUP_ONLY=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      die "Unknown option: $1"
      ;;
  esac
done

require_node
ensure_pnpm
ensure_postgres
ensure_env_files

log "Installing workspace dependencies."
(cd "${STORE}" && pnpm install)

log "Running Medusa migrations."
(cd "${STORE}/apps/backend" && pnpm exec medusa db:migrate)

if [[ "${SETUP_ONLY}" -eq 1 ]]; then
  log "Setup complete."
  exit 0
fi

log "Starting backend and storefront."
cd "${STORE}"
exec pnpm dev
