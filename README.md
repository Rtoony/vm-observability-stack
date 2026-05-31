# VM Observability Stack

A drop-in, self-hosted **monitoring + logging + visualization + alerting** stack
for a single Linux VM, packaged as Docker Compose. Built to give one VM (here:
an internal company **CAD-standards website** plus its database tools/apps) a
single "is-everything-healthy?" pane of glass, searchable logs, and alerts that
reach a human when something breaks.

It mirrors a proven homelab pattern — `Prometheus → exporters → Grafana`, with
`Loki` for logs, `Alertmanager` for routing, and `Uptime Kuma` as an independent
watchdog — adapted for a single containerized host at the office.

> **This repo is a handoff package.** It was scaffolded as a secret-free,
> runnable starting point to be finished on the target VM. If you are the
> builder (e.g. Codex CLI), **start with [`docs/CODEX_BRIEF.md`](docs/CODEX_BRIEF.md).**

## What's in the box

| Layer | Tool |
|---|---|
| Metrics | Prometheus + node_exporter + cAdvisor + postgres_exporter + blackbox_exporter |
| Logs | Loki + Promtail |
| Dashboards | Grafana (datasources + dashboards provisioned as code) |
| Alerting | Alertmanager → email + Slack/Teams + Telegram |
| Uptime | Uptime Kuma (independent watchdog + status page) |
| Edge | Caddy (TLS + reverse proxy; the only exposed service) |
| Self-heal | autoheal (restarts unhealthy containers) |

## Quick start

```bash
git clone <this-repo> vm-observability-stack && cd vm-observability-stack
cp .env.example .env          # fill in hostname, Grafana pw, DB DSN, alert channels
make validate                 # static-check all configs (uses official tool images)
make up                       # render secrets from .env + start the stack
```

Then open `https://grafana.<your-domain>` and `https://status.<your-domain>`.

## Prerequisites

- A Linux VM with **Docker Engine + Docker Compose v2**.
- Outbound internet for image pulls + alert delivery (internal-only is fine).
- A read-only monitoring role on the database you want to watch.

## Documentation

- **[docs/CODEX_BRIEF.md](docs/CODEX_BRIEF.md)** — the build contract / handoff brief (read first).
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — topology, components, sizing, growth path.
- [docs/ROADMAP.md](docs/ROADMAP.md) — phased build with per-phase acceptance criteria.
- [docs/SECURITY.md](docs/SECURITY.md) — secrets, exposure, TLS, auth, hardening.
- [docs/RUNBOOK.md](docs/RUNBOOK.md) — day-2 ops: alerts, silences, backups, dashboards.
- [docs/FUTURE-SERVICES.md](docs/FUTURE-SERVICES.md) — what else this VM could host (wiki, Git, DB admin, SSO, automation).

## Extras included

- `make install-docker` — provision Docker + Compose on a fresh VM.
- `make dashboards` — pull community dashboards (1860/893/9628/7587), datasource-rewritten.
- `make up-alloy` — run with Grafana Alloy instead of Promtail.
- Teams alert templates (Power Automate + prometheus-msteams) in [`alertmanager/templates/`](alertmanager/templates/).

## Security in one line

The repo is **public and contains zero secrets**. All real values live in `.env`
(gitignored); `alertmanager.yml` is rendered from a template at deploy time. Only
Caddy is network-exposed — everything else binds to localhost or the internal
Docker network. See [docs/SECURITY.md](docs/SECURITY.md).

## License

MIT — see [LICENSE](LICENSE).
