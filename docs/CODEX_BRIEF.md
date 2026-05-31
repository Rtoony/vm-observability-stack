# Codex CLI Handoff Brief

> **You are the builder.** This repo is a planned, secret-free scaffold authored
> as a starting point. Your job is to bring it up on the target VM, fill in the
> office-specific blanks, verify each phase, and harden it. This document is your
> contract: read it fully before touching anything.

---

## 1. Mission

Stand up a **single-VM observability stack** (metrics + logs + dashboards +
alerting) for an **internal company CAD-standards website and associated
database tools/apps** running on one Linux VM. It must give a single
"is-everything-healthy?" pane of glass, retain history, and alert a human when
something breaks.

The design deliberately **mirrors an existing, proven homelab pattern**:
`Prometheus → exporters → Grafana`, with `Loki` for logs, `Alertmanager` for
routing, and `Uptime Kuma` as an independent watchdog/status page. You are not
inventing an architecture — you are landing this one.

## 2. Operating context

- **Target:** one Linux VM on the corporate LAN. Internal-only, **but has
  internet egress** (can pull images, send outbound alerts).
- **Scope today:** this one VM. **Design for a 2nd host later** without
  re-architecting (just add scrape targets + a node_exporter on the new host).
- **Runtime:** Docker + Docker Compose v2. Everything is containers.
- **Repo is PUBLIC.** Treat it as such forever (see §6 — Hard constraints).

## 3. Architecture (what each piece does)

| Service | Role | Exposure |
|---|---|---|
| **Caddy** | TLS + reverse proxy; the *only* network-exposed service | `:80/:443` |
| **Prometheus** | Metrics scrape + TSDB + alert evaluation | `127.0.0.1:9090` |
| **node_exporter** | Host CPU/mem/disk/net | network-internal |
| **cAdvisor** | Per-container metrics | network-internal |
| **postgres_exporter** | CAD database metrics | network-internal |
| **blackbox_exporter** | Synthetic HTTP probes of the CAD site/apps | network-internal |
| **Loki** | Log store | `127.0.0.1:3100` |
| **Promtail** | Ships Docker + journal + file logs to Loki | network-internal |
| **Alertmanager** | Routes alerts → email + Slack/Teams + Telegram | `127.0.0.1:9093` |
| **Grafana** | Dashboards (provisioned as code) | `127.0.0.1:3000` → Caddy |
| **Uptime Kuma** | Independent up/down + shareable status page | `127.0.0.1:3001` → Caddy |
| **autoheal** | Restarts any container that goes unhealthy | network-internal |

Data flow: exporters expose `/metrics` → Prometheus scrapes on the `monitoring`
Docker network → alert rules evaluate → Alertmanager fans out. Promtail tails
logs → Loki. Grafana reads both Prometheus and Loki. Uptime Kuma probes
independently so it still reports even if Prometheus is down.

See `docs/ARCHITECTURE.md` for the full diagram and `docs/RUNBOOK.md` for day-2 ops.

## 4. Decisions already made (and how to change them)

| Decision | Default | Why | To change |
|---|---|---|---|
| DB engine | **Postgres** | Matches reference homelab | Uncomment `mysqld-exporter` in `docker-compose.yml`, set `MYSQL_DSN`, swap the `postgres.rules.yml` |
| Reverse proxy | **Caddy** | Fully declarative, auto-TLS, no click-ops | Replace `caddy` service + `caddy/Caddyfile` with Nginx Proxy Manager / Traefik |
| TLS | **Caddy internal CA** | Hostname is `*.example.internal` (not publicly resolvable) | Public DNS → delete `tls internal`; or use a DNS-01 plugin / corporate CA (see `docs/SECURITY.md`) |
| Log retention | **14 days** (Loki) | Sane default for one VM | `loki/loki-config.yml` → `retention_period` |
| Metric retention | **45 days / 10GB** | " | `.env` → `PROM_RETENTION*` |
| Image tags | **Pinned (2026-05)** | Reproducible | Verify against current upstream releases and bump deliberately — do not float to `:latest` |

If you change a decision, **note it in `docs/ARCHITECTURE.md`** so the doc stays true.

## 5. Fill-in-the-blanks (everything office-specific)

All real values live in `.env` (gitignored) — never in committed files.

1. `cp .env.example .env` and set every value. Required: `BASE_DOMAIN`,
   `GF_ADMIN_PASSWORD`, `DATA_SOURCE_NAME`, and at least one alert channel.
2. **Blackbox targets** — `prometheus/prometheus.yml`, job `blackbox-http`:
   replace `https://cad.example.internal/...` with the real internal URLs to watch.
3. **External labels** — `prometheus/prometheus.yml` `external_labels.site` and
   the `host:` labels: set to your real VM/site identity.
4. **DB monitoring role** — create a read-only role on the CAD DB
   (`CREATE USER monitor ...; GRANT pg_monitor TO monitor;`), put its DSN in
   `DATA_SOURCE_NAME`.
5. **Alert channels** — email is on by default. To add Slack/Teams/Telegram,
   **uncomment their blocks** in `alertmanager/alertmanager.yml.tmpl`, set the
   matching vars in `.env`, then `make bootstrap` (a blank webhook/token is
   invalid, so only enable channels you've filled).
6. **Teams specifically** — Microsoft retired O365 connector webhooks. Use a
   Power Automate "Workflows" webhook or the `prometheus-msteams` bridge; see
   `docs/RUNBOOK.md` → "Microsoft Teams alerts".
7. **Caddy auth** — if exposing Prometheus/Alertmanager via Caddy, generate a
   bcrypt hash (`caddy hash-password`) and uncomment those site blocks.

### Ready-made templates & helpers (already in the repo)
- `make install-docker` — install Docker + Compose on a fresh VM (apt/dnf).
- `make dashboards` — fetch + datasource-rewrite the community dashboards
  (Node Exporter Full 1860, Docker 893, Postgres 9628, Blackbox 7587).
- **Teams**: `alertmanager/templates/` has a Power Automate Adaptive Card
  (`teams-powerautomate-card.json`) and a prometheus-msteams template, with full
  wiring steps in that folder's README. Microsoft retired O365 connectors — use
  Power Automate (no extra container) first.
- **Alloy option**: `make up-alloy` swaps Promtail for Grafana Alloy
  (`alloy/config.alloy` + `docker-compose.alloy.yml`).
- **Growth**: `docs/FUTURE-SERVICES.md` is the roadmap for other internal apps
  this VM could host (wiki, Git, DB admin, SSO, automation) — the monitoring
  stack already covers any container you add.

## 6. Hard constraints (do NOT violate)

- **NEVER commit secrets.** No tokens, passwords, webhook URLs, real internal
  hostnames/IPs, or company identifiers in any tracked file. `.env`,
  `alertmanager/alertmanager.yml`, and `*.local.yml` are gitignored — keep it
  that way. If you add a new secret-bearing file, gitignore it first.
- **Keep sensitive services off the network.** Prometheus, Alertmanager,
  cAdvisor, Loki have **no auth** — they stay bound to `127.0.0.1` or
  network-internal. Only Caddy (and what it fronts with auth) is exposed.
- **Pin image tags.** No `:latest` in committed compose.
- **Don't float the public repo into private company detail.** Generic
  placeholders only. If a real value must exist on the VM, it lives in `.env`.

## 7. Build order & acceptance criteria

Follow `docs/ROADMAP.md`. Each phase has a definition of done — **verify before
moving on**. Summary:

- **P0 Prep:** Docker installed; `make validate` passes; `.env` created.
- **P1 Core metrics:** `make up`; Grafana reachable via Caddy; "CAD VM Overview"
  dashboard shows live host data; `up{job="node"}==1`.
- **P2 App/DB:** postgres_exporter `pg_up==1`; blackbox `probe_success==1` for
  every real target; Uptime Kuma monitors + status page configured.
- **P3 Logs:** Loki receiving from Promtail; logs queryable in Grafana Explore;
  "Recent errors" panel populating.
- **P4 Alerting:** `amtool check-config` clean; **test-fire each channel** (use
  `amtool alert add` or stop a container) and confirm receipt on email/Teams/
  Telegram.
- **P5 Hardening:** Grafana behind real auth (SSO/LDAP if available); internal
  services confirmed not network-exposed; retention sized to disk; config
  backup in place; reboot test (stack auto-starts, autoheal works).

## 8. How to validate your work

```bash
make validate            # static checks: compose, promtool, amtool, caddy
make bootstrap           # render alertmanager.yml from .env (before first up)
make up                  # bring it all up
make ps                  # all containers healthy?
make logs S=prometheus   # inspect a single service
curl -s http://127.0.0.1:9090/-/healthy            # Prometheus
curl -s http://127.0.0.1:9090/api/v1/targets | jq '.data.activeTargets[].health'
```

## 9. Definition of done (whole project)

A coworker can open `https://grafana.<domain>`, see the CAD VM and site health at
a glance; an outage on the CAD site pages a human within ~2 minutes on every
configured channel; logs for the last 14 days are searchable in one place; the
stack survives a VM reboot unattended; and **nothing secret is in git history.**

## 10. Out of scope (don't build these unless asked)

- The CAD application itself or its database (this monitors them, it is not them).
- Long-term metric storage (Thanos/Mimir), HA/clustering, multi-tenant Loki.
- Backups of the CAD app data (separate concern; this repo backs up only its
  own config — which is already in git).
