#!/usr/bin/env bash
# Render secret-bearing config templates from .env, then sanity-check.
# Idempotent: safe to re-run after editing .env.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [[ ! -f .env ]]; then
  echo "ERROR: .env not found. Run:  cp .env.example .env  and fill it in." >&2
  exit 1
fi

# Load .env so envsubst can see the vars (export every assignment).
set -a
# shellcheck disable=SC1091
source .env
set +a

echo "==> Rendering alertmanager/alertmanager.yml from template"
# Only substitute the variables we know about, so Alertmanager's own
# ${ }-free Go templates and any stray $ stay intact.
VARS='${SMTP_SMARTHOST} ${SMTP_FROM} ${SMTP_REQUIRE_TLS} ${SMTP_AUTH_USERNAME} ${SMTP_AUTH_PASSWORD} ${SMTP_TO} ${SLACK_WEBHOOK_URL} ${SLACK_CHANNEL} ${TEAMS_WEBHOOK_URL} ${TELEGRAM_BOT_TOKEN} ${TELEGRAM_CHAT_ID}'
envsubst "$VARS" < alertmanager/alertmanager.yml.tmpl > alertmanager/alertmanager.yml
echo "    wrote alertmanager/alertmanager.yml (gitignored)"

echo "==> Default is email-only. To add Slack/Teams/Telegram, uncomment their"
echo "    blocks in alertmanager/alertmanager.yml.tmpl, set the vars in .env,"
echo "    re-run 'make bootstrap', then 'make check-alertmanager'."
echo "==> Bootstrap complete."
