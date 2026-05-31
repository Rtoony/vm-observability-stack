#!/usr/bin/env bash
# Static validation of every config in the repo. Uses the official tool images
# so nothing needs to be installed locally except Docker.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
fail=0
run() { echo "==> $1"; shift; "$@" || { echo "    FAILED"; fail=1; }; }

run "docker compose config (schema + interpolation)" \
  docker compose config -q

run "promtool: prometheus.yml" \
  docker run --rm --entrypoint promtool -v "$ROOT/prometheus:/p" prom/prometheus:v2.53.0 \
  check config /p/prometheus.yml

run "promtool: alert rules" \
  docker run --rm --entrypoint promtool -v "$ROOT/prometheus/rules:/r" prom/prometheus:v2.53.0 \
  check rules /r/host.rules.yml /r/containers.rules.yml /r/apps.rules.yml

if [[ -f alertmanager/alertmanager.yml ]]; then
  run "amtool: alertmanager.yml" \
    docker run --rm --entrypoint amtool -v "$ROOT/alertmanager:/a" prom/alertmanager:v0.27.0 \
    check-config /a/alertmanager.yml
else
  echo "==> SKIP amtool (run 'make bootstrap' first to render alertmanager.yml)"
fi

run "caddy validate: Caddyfile" \
  docker run --rm -e BASE_DOMAIN=example.internal -e ACME_EMAIL=a@b.c \
  -v "$ROOT/caddy/Caddyfile:/etc/caddy/Caddyfile:ro" caddy:2.8 \
  caddy validate --config /etc/caddy/Caddyfile

if [[ $fail -eq 0 ]]; then echo "ALL CHECKS PASSED"; else echo "SOME CHECKS FAILED" >&2; fi
exit $fail
