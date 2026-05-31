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
Microsoft **retired the O365 "Incoming Webhook" connectors**. Two supported paths:

1. **Power Automate "Workflows" webhook (recommended)**
   - In Teams: channel ⋯ → Workflows → "Post to a channel when a webhook request
     is received". Copy the generated HTTP POST URL into `TEAMS_WEBHOOK_URL`.
   - Alertmanager's `webhook_configs` posts its JSON; format the Adaptive Card in
     the flow. Re-run `make bootstrap`.
2. **prometheus-msteams bridge**
   - Run the `prometheus-msteams` container, point Alertmanager's webhook at it,
     and give it a card template. Heavier but produces nicer cards.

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
