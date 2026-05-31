# Microsoft Teams alert templates

Microsoft **retired the O365 "Incoming Webhook" connectors**, so the old
"paste a webhook URL" path is going away. Two supported ways to get Alertmanager
alerts into a Teams channel — pick one.

## Option A — Power Automate "Workflows" webhook (recommended, no extra container)

`teams-powerautomate-card.json` is a ready Adaptive Card for this path.

1. **Teams** → target channel → `⋯` → **Workflows** → template
   *"Post to a channel when a webhook request is received."* Create it; copy the
   generated **HTTP POST URL** into `.env` as `TEAMS_WEBHOOK_URL`.
2. In **alertmanager.yml.tmpl**, uncomment the Teams `webhook_configs` block in
   `critical-fanout`, then `make bootstrap`. Alertmanager now POSTs its standard
   JSON payload to the flow.
3. In the flow, after the trigger add:
   - **Select** action: From `@{triggerBody()?['alerts']}`, map each item to
     `concat('• ', item()?['annotations']?['summary'], ' — ', item()?['annotations']?['description'])`.
   - **Compose/Join** the Select output with `decodeUriComponent('%0A')` (newline)
     → store in a variable named **`AlertSummaryLines`**.
   - **Post adaptive card in a chat or channel**: paste the contents of
     `teams-powerautomate-card.json`. The `@{...}` tokens are Power Automate
     expressions that read the HTTP trigger body; `@{variables('AlertSummaryLines')}`
     pulls in the per-alert lines you built above.

   Optional: define the trigger's **Request Body JSON Schema** using the
   Alertmanager payload (see `docs/RUNBOOK.md` → "Alertmanager webhook payload")
   so the dynamic-content picker offers the fields by name.

## Option B — prometheus-msteams bridge (extra container)

Use `msteams-bridge-card.tmpl` with the `prometheus-msteams` service in
`docker-compose.msteams.yml`:

```bash
docker compose -f docker-compose.yml -f docker-compose.msteams.yml up -d
```

Point Alertmanager's Teams `webhook_configs.url` at `http://msteams:2000/alertmanager`
(internal network) instead of the Power Automate URL, and set the bridge's
connector/Power-Automate URL via its config. Heavier, but renders cards
server-side and centralizes formatting.
