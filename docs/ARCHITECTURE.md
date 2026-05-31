# Architecture

## Topology

```
                          Internet (egress only: image pulls, outbound alerts)
                                        ▲
   corporate LAN clients               │
        │                              │
        ▼                              │
   ┌─────────┐   :443 (TLS)            │
   │  Caddy  │◀───────────────── only exposed service
   └────┬────┘
        │ reverse_proxy (internal Docker network "monitoring")
        ├────────────────▶ Grafana  :3000   (dashboards, single pane)
        └────────────────▶ Uptime Kuma :3001 (status page)

   ── monitoring network (no host ports unless noted) ──────────────────────
        Prometheus :9090 ──scrapes──▶ node_exporter :9100
              │                       cadvisor :8080
              │                       postgres_exporter :9187
              │                       blackbox_exporter :9115 ──probes──▶ CAD site/apps
              │
              ├── evaluates alert rules ──▶ Alertmanager :9093 ──▶ email / Slack / Teams / Telegram
              │
        Promtail ──tails Docker+journal+files──▶ Loki :3100 ──read by──▶ Grafana
        autoheal ──restarts unhealthy containers (watches docker.sock)
```

## Why this shape (homelab lineage)

The reference homelab runs Prometheus + exporters + Grafana for metrics, an
independent Uptime Kuma as an external watchdog, and systemd watchdog timers for
self-healing. This stack keeps that spine and adapts it for a single
containerized VM at the office:

- **No GPU exporter** — the homelab watches an RTX GPU; here the "special"
  subsystem is the **database**, so `postgres_exporter` takes that slot.
- **Logging upgraded** — the homelab leans on journald + ad-hoc log reads; here
  logs are centralized into **Loki** so metrics and logs share one Grafana pane.
- **Watchdog timers → autoheal + healthchecks** — same goal (self-healing),
  expressed in Docker terms.
- **Independent status page kept** — Uptime Kuma is deliberately separate from
  Prometheus so a Prometheus outage doesn't blind you to a site outage.

## Components

- **Caddy** — TLS termination + reverse proxy. Only `:80/:443` are published.
  Internal CA by default (private hostname); swap to Let's Encrypt/DNS-01 or a
  corporate CA for trusted certs.
- **Prometheus** — 15s scrape, rules in `prometheus/rules/*.rules.yml`,
  retention 45d/10GB (tunable). Lifecycle API enabled for hot reload.
- **node_exporter / cAdvisor / postgres_exporter / blackbox_exporter** — the
  four metric sources: host, containers, database, synthetic site probes.
- **Loki + Promtail** — single-binary filesystem Loki (14d retention) fed by
  Promtail from Docker logs, the systemd journal, and `/var/log/*.log`.
- **Alertmanager** — grouping, inhibition, and fan-out routing. Critical alerts
  go to every configured channel; info-level is email-only and rate-limited.
- **Grafana** — datasources and dashboards provisioned from
  `grafana/provisioning/` (code, not click-ops). Ships with a "CAD VM Overview"
  dashboard; import community boards (IDs in RUNBOOK) for depth.
- **Uptime Kuma** — manual monitors + public status page.
- **autoheal** — restarts containers reporting `unhealthy`.

## Networking & exposure

| Published to host | Bound to | Rationale |
|---|---|---|
| Caddy 80/443 | all interfaces | the only intended entry point |
| Grafana 3000 | 127.0.0.1 | dev access; users go via Caddy |
| Prometheus 9090 | 127.0.0.1 | no auth — never expose to LAN |
| Alertmanager 9093 | 127.0.0.1 | no auth |
| Loki 3100 | 127.0.0.1 | no auth |
| Uptime Kuma 3001 | 127.0.0.1 | users go via Caddy |
| exporters, promtail, autoheal | none | reachable only on the Docker network |

## Sizing (single host, one VM monitored)

- **CPU/RAM:** ~2–4 vCPU, 4–8 GB RAM is comfortable.
- **Disk:** metrics ~a few GB/month for one host; **logs are the swing factor**
  (depends on app chattiness). Put `*_data` volumes on a dedicated mount if
  possible; set retention before going live.

## Growth path (2nd host later)

1. Install `node_exporter` (and cAdvisor if it runs containers) on the new host.
2. Add it to the `node`/`cadvisor` jobs in `prometheus.yml` (or switch to
   file-based service discovery under `prometheus/targets/`).
3. Add its URLs to the `blackbox-http` job. No other changes needed.
