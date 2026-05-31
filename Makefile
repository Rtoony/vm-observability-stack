# VM Observability Stack — convenience targets.
# Requires: Docker + Docker Compose v2.
.DEFAULT_GOAL := help
SHELL := /usr/bin/env bash

.PHONY: help install-docker bootstrap validate check-alertmanager dashboards up up-alloy down restart logs ps reload-prometheus pull

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
	  awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

install-docker: ## Install Docker Engine + Compose on a fresh VM (uses sudo)
	@bash scripts/install-docker.sh

bootstrap: ## Render secret configs from .env (run before first 'up')
	@bash scripts/bootstrap.sh

dashboards: ## Fetch community dashboards (1860/893/9628/7587) into provisioning
	@bash scripts/fetch-dashboards.sh

validate: ## Static-check every config via official tool images
	@bash scripts/validate.sh

check-alertmanager: ## Validate the rendered alertmanager.yml only
	@docker run --rm --entrypoint amtool -v "$$PWD/alertmanager:/a" prom/alertmanager:v0.27.0 \
	  check-config /a/alertmanager.yml

up: bootstrap ## Render configs then start the full stack (Postgres profile)
	@docker compose --profile postgres up -d
	@echo "Grafana:  https://grafana.$$(grep -E '^BASE_DOMAIN=' .env | cut -d= -f2)"
	@echo "Status:   https://status.$$(grep -E '^BASE_DOMAIN=' .env | cut -d= -f2)"

up-alloy: bootstrap ## Start the stack using Grafana Alloy instead of Promtail
	@docker compose -f docker-compose.yml -f docker-compose.alloy.yml --profile postgres up -d
	@docker compose stop promtail 2>/dev/null || true
	@echo "Alloy enabled; promtail stopped to avoid double-shipping logs."

down: ## Stop the stack (keeps volumes/data)
	@docker compose --profile postgres down

restart: ## Restart the stack
	@docker compose --profile postgres restart

logs: ## Tail logs (usage: make logs S=grafana)
	@docker compose logs -f --tail=100 $(S)

ps: ## Show container status
	@docker compose ps

reload-prometheus: ## Hot-reload Prometheus after editing rules/config
	@curl -fsS -X POST http://127.0.0.1:9090/-/reload && echo "reloaded"

pull: ## Pull latest pinned images
	@docker compose --profile postgres pull
