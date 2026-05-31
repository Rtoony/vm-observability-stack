# Runbook — day-2 operations

## Bring up / tear down
```bash
make up        # render configs + start everything
make ps        # status
make down      # stop (data volumes preserved)
make logs S=grafana   # tail one service
```

## Edit Prometheus rules or scrape config
1. Edit `prometheus/prometheus.yml` or `prometheus/rules/*.rules.yml`.
2. `make validate` (or `docker run ... promtool check`).
3. Hot reload without downtime: `make reload-prometheus`.

## Add a new HTTP target to watch
- Add the URL under the `blackbox-http` job in `prometheus/prometheus.yml`, then
  `make reload-prometheus`. Also add it as an Uptime Kuma monitor for the status page.

## Add a second host
See `docs/ARCHITECTURE.md` → "Growth path". Install node_exporter on the host,
add it to the `node` job, reload Prometheus.

## Silence / manage alerts
```bash
# list active alerts
docker compose exec alertmanager amtool alert
# silence everything for a host for 2h during maintenance
docker compose exec alertmanager amtool silence add instance="cad-vm" --duration=2h --comment="maint"
```

## Microsoft Teams alerts
Microsoft **retired the O365 "Incoming Webhook" connectors**. Ready-to-use card
templates and full step-by-step wiring live in
[`alertmanager/templates/README.md`](../alertmanager/templates/README.md):
- **Power Automate "Workflows" webhook (recommended, no extra container)** —
  uses `alertmanager/templates/teams-powerautomate-card.json`.
- **prometheus-msteams bridge** — uses `alertmanager/templates/msteams-bridge-card.tmpl`
  + `docker-compose.msteams.yml`.

### Alertmanager webhook payload (for the Power Automate trigger schema)
Paste this into the flow trigger's "Request Body JSON Schema" so fields show up
in the dynamic-content picker:
```json
{
  "type": "object",
  "properties": {
    "receiver": { "type": "string" },
    "status": { "type": "string" },
    "externalURL": { "type": "string" },
    "commonLabels": { "type": "object" },
    "commonAnnotations": { "type": "object" },
    "alerts": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "status": { "type": "string" },
          "labels": { "type": "object" },
          "annotations": { "type": "object" },
          "startsAt": { "type": "string" },
          "endsAt": { "type": "string" }
        }
      }
    }
  }
}
```

## Switching to Grafana Alloy (instead of Promtail)
`make up-alloy` starts the stack with the `alloy` service
(`alloy/config.alloy`) and stops `promtail` so logs aren't shipped twice. To
make it permanent, keep using `up-alloy`, or move promtail behind a compose
profile so plain `make up` no longer starts it. Alloy's debug UI is at
`http://127.0.0.1:12345`.

## Pre-loaded community dashboards
Run `make dashboards` on the VM to fetch Node Exporter Full (1860), Docker/
cAdvisor (893), PostgreSQL (9628), and Blackbox (7587) into the provisioning
folder (datasource UIDs auto-rewritten), then `docker compose restart grafana`.

## Slack alerts
Create an Incoming Webhook, put it in `SLACK_WEBHOOK_URL`, set `SLACK_CHANNEL`,
`make bootstrap`, keep the `slack_configs` block.

## Telegram alerts
1. Create a bot via **@BotFather** → token → `TELEGRAM_BOT_TOKEN`.
2. Get the chat id: message the bot, then
   `curl https://api.telegram.org/bot<token>/getUpdates` and read `chat.id` →
   `TELEGRAM_CHAT_ID`.
3. `make bootstrap`. (Note: confirm a personal bot is acceptable under company policy.)

## Test-fire an alert
```bash
# synthetic
docker compose exec alertmanager amtool alert add test severity=critical \
  summary="test page" --alertmanager.url=http://localhost:9093
# real: trip a rule
docker stop vmobs-node-exporter      # → NodeExporterDown in ~2m
docker start vmobs-node-exporter     # → [RESOLVED]
```

## Useful Grafana dashboards to import (Dashboards → Import → ID)
- **1860** — Node Exporter Full (host deep-dive)
- **893** — Docker / cAdvisor
- **9628** — PostgreSQL (postgres_exporter)
- **7587** — Blackbox Exporter (probe health)

## Backups
- Config: it's all in git (this repo) — push it. `.env` → your secret store.
- Stateful volumes (optional snapshots): `grafana_data`, `uptimekuma_data`,
  `prometheus_data`, `loki_data`. Metrics/logs are largely reproducible; Grafana
  and Uptime Kuma hold the only hand-made state worth snapshotting.

## Upgrading images
Bump the pinned tag in `docker-compose.yml`, review release notes (esp. Grafana
and Loki schema changes), `make validate`, `make pull`, `make up`.
