#!/bin/bash
# Environment for every host-side dev process, sourced by .niteshift/setup and by each
# service in .niteshift/services.yaml.
#
# bin/start applies this same precedence (shell > .env.development > .env.services) before
# handing off to phrocs, but phrocs is an interactive terminal UI with no usable headless
# mode here, so `ns` supervises the individual processes instead and they need the env
# themselves.

REPOSITORY_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export REPOSITORY_ROOT

# Only set names the caller has not already set, and skip 1Password references, which are
# meaningless without the `op` CLI.
source_env_defaults() {
    [[ -f "$1" ]] || return 0
    while IFS='=' read -r name value; do
        [[ -z "$name" || "$name" == \#* ]] && continue
        [[ "$value" == *op://* ]] && continue
        if [[ -z "${!name:-}" ]]; then
            export "$name=$value"
        fi
    done < "$1"
    return 0
}

# The pinned Node.js from .nvmrc, installed beside the sandbox's own newer/older one by
# .niteshift/setup so this repository's toolchain matches CI without replacing it.
NODE_DIR="/opt/node-v$(tr -d 'v \n' < "$REPOSITORY_ROOT/.nvmrc")"
[[ -x "$NODE_DIR/bin/node" ]] && export PATH="$NODE_DIR/bin:$PATH"
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0

# sqlx-cli, which the pytest session shells out to when it builds the persons test
# database. Kept out of $HOME so a rebuilt home directory does not lose it.
export CARGO_HOME="${CARGO_HOME:-/opt/cargo}"
export RUSTUP_HOME="${RUSTUP_HOME:-/opt/rustup}"
[[ -d "$CARGO_HOME/bin" ]] && export PATH="$CARGO_HOME/bin:$PATH"

source_env_defaults "$REPOSITORY_ROOT/.env.local"
source_env_defaults "$REPOSITORY_ROOT/.env.development"
source_env_defaults "$REPOSITORY_ROOT/.env.services"

# Tracing needs the observability compose profile, which this stack does not run.
export OTEL_SDK_DISABLED="${OTEL_SDK_DISABLED:-true}"
export DAGSTER_HOME="$REPOSITORY_ROOT/.dagster_home"

# Databases whose URLs bin/start composes from PGHOST/PGPORT rather than declaring flat.
export PERSONS_DATABASE_URL=${PERSONS_DATABASE_URL:-postgres://posthog:posthog@${PGHOST:-db}:${PGPORT:-5432}/posthog_persons}
export PERSONS_READONLY_DATABASE_URL=${PERSONS_READONLY_DATABASE_URL:-$PERSONS_DATABASE_URL}
export PERSONS_WRITE_DATABASE_URL=${PERSONS_WRITE_DATABASE_URL:-$PERSONS_DATABASE_URL}
export PERSONS_READ_DATABASE_URL=${PERSONS_READ_DATABASE_URL:-$PERSONS_READONLY_DATABASE_URL}
export PERSONS_DB_WRITER_URL=${PERSONS_DB_WRITER_URL:-$PERSONS_DATABASE_URL}
export PERSONS_DB_READER_URL=${PERSONS_DB_READER_URL:-$PERSONS_READONLY_DATABASE_URL}

# The dev stack's Caddy moves aside for niteshift-proxy and stops matching on Host, so the
# preview domain reaches the app instead of only localhost.
export CADDY_HOST="${CADDY_HOST:-:8000}"
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-posthog}"
export COMPOSE_FILES=(
    -f "$REPOSITORY_ROOT/docker-compose.dev.yml"
    -f "$REPOSITORY_ROOT/docker-compose.profiles.yml"
    -f "$REPOSITORY_ROOT/.niteshift/files/docker-compose.niteshift.yml"
)

# The browser reaches the app through a preview host, not localhost, so Vite assets have to
# load from whatever origin served the page. An empty JS_URL makes Django emit relative
# script tags, which work through the preview and on localhost alike.
export JS_URL=""
export VITE_ALLOWED_HOSTS="${VITE_ALLOWED_HOSTS:-.preview.niteshift.dev,localhost}"
# Django checks the Origin of every unsafe request against this list once it sees the
# proxy's X-Forwarded-Proto, so a form or API call made from the preview needs the preview
# origin here. Niteshift injects the URL from the second task onward; derive it before
# that, when services.yaml has not been committed yet.
PREVIEW_ORIGIN="${NITESHIFT_PORT_8010_URL:-}"
if [[ -z "$PREVIEW_ORIGIN" && -n "${NITESHIFT_TASK_ID:-}" ]]; then
    PREVIEW_ORIGIN="https://ns-8010-${NITESHIFT_TASK_ID#task_}.preview.niteshift.dev"
fi
export EXTRA_CSRF_TRUSTED_ORIGINS="${PREVIEW_ORIGIN:-http://localhost:8010}"

if [[ -f "$REPOSITORY_ROOT/.venv/bin/activate" ]]; then
    # shellcheck disable=SC1091
    source "$REPOSITORY_ROOT/.venv/bin/activate"
fi
