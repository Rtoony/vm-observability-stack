# Roadmap — phased build with acceptance criteria

Build order mirrors the homelab rule **"Ship the baseline. Optimize offline."**
Verify each phase's *Definition of done* before advancing. Check boxes as you go.

---

## Phase 0 — Prep
- [ ] Docker Engine + Compose v2 installed on the VM (`docker compose version`).
- [ ] Repo cloned to the VM.
- [ ] `cp .env.example .env`; fill `BASE_DOMAIN`, `GF_ADMIN_PASSWORD`.
- [ ] `make validate` passes (compose + promtool + caddy).
- [ ] DNS / hosts entries for `grafana.<domain>` and `status.<domain>` resolve to the VM.

**Done when:** `make validate` is green and the hostnames resolve.

---

## Phase 1 — Core metrics (the baseline)
- [ ] `make up` brings up Caddy, Prometheus, node_exporter, cAdvisor, Grafana.
- [ ] `https://grafana.<domain>` loads (accept internal-CA cert warning if applicable).
- [ ] Prometheus targets healthy: `node` and `cadvisor` are `up`.
- [ ] "CAD VM Overview" dashboard shows live CPU/mem/disk.

**Done when:** you can watch the VM's vitals in Grafana in real time.

---

## Phase 2 — App & database visibility
- [ ] Create the read-only DB monitor role; set `DATA_SOURCE_NAME`.
- [ ] `pg_up == 1` in Prometheus.
- [ ] Replace blackbox targets with the real CAD site/app URLs.
- [ ] `probe_success == 1` for every real target; TLS cert-expiry metric present.
- [ ] Uptime Kuma: add monitors for the CAD site + Grafana; publish the status page.

**Done when:** site, apps, and DB health are all visible (and double-covered by Kuma).

---

## Phase 3 — Logs
- [ ] Loki up; Promtail shipping (check `make logs S=promtail` for push errors).
- [ ] In Grafana Explore (Loki), `{job="docker"}` returns container logs.
- [ ] Journal + `/var/log/*.log` visible.
- [ ] "Recent errors (Loki)" panel populates.

**Done when:** last 14 days of logs are searchable in Grafana alongside metrics.

---

## Phase 4 — Alerting
- [ ] Fill alert channel vars in `.env`; `make bootstrap`.
- [ ] Delete unused receiver blocks; `make check-alertmanager` is clean.
- [ ] **Test-fire each channel** and confirm receipt:
  - Email: `docker compose exec alertmanager amtool alert add test severity=critical`
  - Or trigger a real rule: `docker stop vmobs-node-exporter` → `NodeExporterDown`.
- [ ] Confirm the alert arrives on **email**, **Teams/Slack**, and **Telegram**.
- [ ] Confirm `[RESOLVED]` follow-ups arrive after recovery.

**Done when:** a real failure reaches a human on every configured channel within ~2 min.

---

## Phase 5 — Hardening & day-2
- [ ] Grafana behind real auth: corporate SSO/LDAP if available, else strong
      admin + read-only viewer accounts; sign-up disabled (already set).
- [ ] Confirm Prometheus/Alertmanager/Loki/cAdvisor are **not** reachable from
      another LAN host (`curl` from a different machine should fail/refuse).
- [ ] Retention sized to the data disk; alert on disk fill is active.
- [ ] Config backup: repo pushed; `.env` backed up to your secret store
      (NOT git). Optionally snapshot Grafana/Uptime Kuma volumes.
- [ ] Reboot test: VM reboots → stack auto-starts (`restart: unless-stopped`),
      autoheal recovers an intentionally-killed container.
- [ ] Import deeper community dashboards (see RUNBOOK: 1860, 893, 9628, 7587).

**Done when:** it survives a reboot unattended and exposes nothing it shouldn't.

---

## Backlog / optional
- [ ] Consolidate Promtail + Prometheus agent into **Grafana Alloy** (one agent).
- [ ] Add a 2nd host (see ARCHITECTURE "Growth path").
- [ ] Log-based alerts via Loki ruler (e.g., error-rate spike on the CAD site).
- [ ] Power Automate / prometheus-msteams bridge for richer Teams cards.
