#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ ! -e .env.final ]; then
    umask 077
    (
        set -C
        for key in FINAL_DB_PASSWORD FINAL_ADMIN_PASSWORD FINAL_DEMO_PASSWORD; do
            value=$(openssl rand -hex 16)
            printf '%s=%s\n' "$key" "$value"
        done > .env.final
    )
fi
exec docker compose --env-file .env.final -f compose.database.yaml -f compose.keycloak.yaml -f compose.app.yaml "$@"
