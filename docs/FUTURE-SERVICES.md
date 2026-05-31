# Should this VM host other services?

Short answer: **yes — and the observability stack you just built is exactly what
makes that safe.** Every new container is automatically covered: cAdvisor sees
its CPU/mem/restarts, blackbox can probe its HTTP endpoint, Promtail/Alloy ships
its logs to Loki, and Caddy can front it with TLS. The VM can grow into a small
**"internal apps appliance"** for the team.

Two rules make that growth sane:

1. **Add an identity layer before you add the 3rd app.** One reverse proxy
   doing per-app SSO/forward-auth beats N apps each with their own logins.
2. **Back up before you depend on it.** Stateful apps (wikis, trackers, DMS)
   hold the only data you can't recreate.

Plug-in checklist when you add any service (≈3 steps): add a Caddy site block →
add it to the blackbox `blackbox-http` targets (and an Uptime Kuma monitor) →
give it a memory/health limit so `autoheal` + the container alerts apply.

---

## Tier 0 — operational glue (add soon, low cost)

| Service | Why | Footprint |
|---|---|---|
| **Backups** — restic / Duplicati / Borgmatic | Off-box copies of app data + DB dumps. The single most important add. | tiny |
| **SSO / forward-auth** — Authentik (full IdP) or Authelia (lightweight) | One login in front of every internal app via Caddy `forward_auth`. Add once you host >2 apps. | small–med |
| **Dozzle** | Zero-config live container log viewer in the browser (complements Loki for quick "tail this container"). | tiny |

## Tier 1 — high fit for a CAD-standards / engineering shop

| Service | Why | Footprint |
|---|---|---|
| **Docs / wiki** — BookStack, Wiki.js, or Outline | The natural home for CAD standards, SOPs, detail libraries. Could *be* the standards site, or sit beside it. | small + DB |
| **Git hosting** — Gitea / Forgejo | "Standards-as-code": CAD config, LISP/Dynamo scripts, title-block templates, this very stack's repo — versioned internally. | small + DB |
| **DB admin UI** — pgAdmin or Adminer | Manage the CAD/app databases without a desktop client. Put it behind SSO. | tiny–small |
| **Internal app builder** — NocoDB or Baserow | Airtable-style apps over Postgres: submittal logs, RFI trackers, project/asset registers — fits your TaskTrack/OrdoCAD work. | small + DB |
| **Automation** — n8n | Intake forms, transmittal notifications, glue between CAD systems, scheduled DB jobs. You already run this elsewhere. | small + DB |

## Tier 2 — domain / AEC-specific

| Service | Why | Footprint |
|---|---|---|
| **PostGIS + tile server** (pg_tileserv / Martin) | Serve site/parcel/civil layers internally; pairs with project-location data. | small–med |
| **Paperless-ngx** | OCR'd archive of specs, transmittals, permits, redlines. | med + DB |
| **File sharing** — Nextcloud (or just Samba) | Controlled internal sharing of drawing sets / deliverables. | med |

## Tier 3 — heavier, only if there's clear demand

| Service | Why | Footprint |
|---|---|---|
| **Metabase / Superset** | Business dashboards on project data (Grafana already covers ops). | med + DB |
| **Model / PDF viewers** (e.g. IFC viewers) | In-browser model review. CPU/RAM heavy. | large |

---

## Guardrails as it grows

- **Right-size the VM.** Tier 0–1 fits the ~2–4 vCPU / 4–8 GB baseline. Each
  Tier 2/3 app with its own DB pushes you toward 8+ vCPU / 16 GB and more disk.
  **Watch it in Grafana** — that's why the stack is there.
- **DB-per-app by default.** Give each app its own sidecar DB (or schema);
  only consolidate onto a shared Postgres when there's a deliberate reason.
- **Expose nothing without auth.** Anything user-facing goes through Caddy with
  SSO; keep ops tooling (Prometheus/Alertmanager/Loki) localhost-only.
- **One compose project per app, not one mega-file.** Keep this monitoring stack
  separate; stand new apps up in their own compose dirs so they version and
  restart independently. The monitoring stack discovers them regardless.

## Suggested order

1. **restic backups** + **Authentik/Authelia** (the appliance's foundation).
2. **BookStack/Wiki.js** for the standards content + **Gitea** for scripts.
3. **pgAdmin** + **NocoDB** for working the databases.
4. **n8n** for automation; domain tools (PostGIS, Paperless) as needs surface.
