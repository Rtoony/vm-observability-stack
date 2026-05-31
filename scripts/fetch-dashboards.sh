#!/usr/bin/env bash
# Download community Grafana dashboards, rewrite their datasource inputs to this
# stack's provisioned UIDs (prometheus / loki), and drop them into the
# provisioning folder so Grafana auto-loads them on next start.
#
# These files are GITIGNORED (large, vendored) — re-run this on the VM instead
# of committing them. Requires: curl, jq, internet egress.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/grafana/provisioning/dashboards/json"
mkdir -p "$OUT"

for tool in curl jq; do
  command -v "$tool" >/dev/null || { echo "ERROR: need '$tool'." >&2; exit 1; }
done

# id : output filename : human name
DASHBOARDS=(
  "1860:node-exporter-full.json:Node Exporter Full"
  "893:docker-cadvisor.json:Docker / cAdvisor"
  "9628:postgres.json:PostgreSQL (postgres_exporter)"
  "7587:blackbox.json:Blackbox Exporter"
)

for entry in "${DASHBOARDS[@]}"; do
  id="${entry%%:*}"; rest="${entry#*:}"; file="${rest%%:*}"; name="${rest#*:}"
  echo "==> [$id] $name -> $file"
  url="https://grafana.com/api/dashboards/${id}/revisions/latest/download"
  # Download, strip the import-time __inputs/__requires, and replace the
  # datasource template variables with our fixed provisioned UIDs.
  curl -fsSL "$url" \
    | jq 'del(.__inputs, .__requires)' \
    | sed -e 's/\${DS_PROMETHEUS}/prometheus/g' \
          -e 's/\${DS_LOKI}/loki/g' \
          -e 's/"datasource": *null/"datasource": {"type":"prometheus","uid":"prometheus"}/g' \
    > "$OUT/$file"
  jq empty "$OUT/$file" && echo "    OK (valid JSON)"
done

echo "==> Done. Restart Grafana to load:  docker compose restart grafana"
