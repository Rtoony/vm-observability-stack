# VM Observability Stack — convenience targets.
# Requires: Docker + Docker Compose v2.
.DEFAULT_GOAL := help
SHELL := /usr/bin/env bash

.PHONY: help bootstrap validate check-alertmanager up down restart logs ps reload-prometheus pull

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
	  awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

bootstrap: ## Render secret configs from .env (run before first 'up')
	@bash scripts/bootstrap.sh

validate: ## Static-check every config via official tool images
	@bash scripts/validate.sh

check-alertmanager: ## Validate the rendered alertmanager.yml only
	@docker run --rm --entrypoint amtool -v "$$PWD/alertmanager:/a" prom/alertmanager:v0.27.0 \
	  check-config /a/alertmanager.yml

up: bootstrap ## Render configs then start the full stack (Postgres profile)
	@docker compose --profile postgres up -d
	@echo "Grafana:  https://grafana.$$(grep -E '^BASE_DOMAIN=' .env | cut -d= -f2)"
	@echo "Status:   https://status.$$(grep -E '^BASE_DOMAIN=' .env | cut -d= -f2)"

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
