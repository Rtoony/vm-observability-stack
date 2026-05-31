# Security notes

> This is a **corporate** VM, not the homelab. Follow your company's IT/security
> policy first; the guidance below is the secure default this scaffold assumes.

## Secrets

- **No secrets in git, ever.** This repo is public. All real values live in
  `.env` (gitignored). `alertmanager/alertmanager.yml` is *rendered* from a
  template at deploy time and is gitignored — only the `.tmpl` is tracked.
- Back up `.env` to your company secret manager / vault, **not** to git.
- If you introduce a new secret-bearing file, add it to `.gitignore` in the
  same commit that creates it.
- Consider **Docker secrets** instead of env vars for the most sensitive values
  (DB password, SMTP creds) if your deployment supports it — mount them as files
  and reference via `*_FILE` env conventions where the image allows.

## Network exposure

- **Only Caddy is published** to the network (`:80/:443`). Everything else binds
  to `127.0.0.1` (local debugging) or is reachable only on the internal Docker
  `monitoring` network.
- Prometheus, Alertmanager, Loki, and cAdvisor have **no authentication** and
  leak substantial internal detail. Do **not** publish them to the LAN. If you
  need remote access, put them behind Caddy with basic auth or SSO (see the
  commented blocks in `caddy/Caddyfile`).
- Verify after deploy: from a *different* LAN host,
  `curl http://<vm-ip>:9090` should refuse/time out. Only 443 should answer.

## TLS

- Default is **Caddy's internal CA** (`tls internal`) because the assumed
  hostname (`*.example.internal`) is not publicly resolvable. Options for
  trusted certs:
  1. **Public DNS + Let's Encrypt** — delete `tls internal`; Caddy auto-issues
     (needs 80/443 reachable from the internet, usually not the case internally).
  2. **DNS-01 challenge** — use a Caddy DNS plugin for your provider; works
     without inbound internet. Best fit for internal hostnames.
  3. **Corporate internal CA** — point Caddy at a cert/key your CA issued.
  4. **Distribute Caddy's root** — push Caddy's generated root CA to client trust
     stores via group policy; keep `tls internal`.

## Authentication

- Grafana: disable anonymous + sign-up (already set). Wire **corporate SSO/LDAP**
  in Phase 5 if available; otherwise use a strong admin password and a separate
  read-only viewer account for coworkers.
- Uptime Kuma: set an admin password on first launch; the *status page* can be
  public-to-LAN while the admin UI stays protected.

## Host hardening (recommended, outside this repo)

- Restrict inbound to 443 (and 80 for ACME/redirect) via the host firewall.
- Keep the Docker socket off the network; only `promtail` and `autoheal` mount
  it (read-only where possible) — both are first-party images, but the socket is
  effectively root, so treat any future socket-mounting service with suspicion.
- Patch cadence for the pinned images; review CVEs when bumping tags.
