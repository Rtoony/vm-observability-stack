#!/usr/bin/env bash
# Install Docker Engine + Compose plugin on a fresh VM from Docker's official
# repository, enable the service, and add the invoking user to the docker group.
# Supports Debian/Ubuntu (apt) and RHEL/Rocky/Alma/Fedora (dnf).
# Re-runnable. Requires sudo.
set -euo pipefail

if command -v docker >/dev/null && docker compose version >/dev/null 2>&1; then
  echo "Docker + Compose already present: $(docker --version)"; exit 0
fi

. /etc/os-release
echo "==> Detected: ${PRETTY_NAME:-unknown}"

install_apt() {
  sudo apt-get update
  sudo apt-get install -y ca-certificates curl gnupg
  sudo install -m 0755 -d /etc/apt/keyrings
  local repo="${ID}"   # debian | ubuntu
  curl -fsSL "https://download.docker.com/linux/${repo}/gpg" \
    | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/${repo} ${VERSION_CODENAME} stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io \
    docker-buildx-plugin docker-compose-plugin
}

install_dnf() {
  sudo dnf -y install dnf-plugins-core
  local repo="https://download.docker.com/linux/centos/docker-ce.repo"
  [ "${ID}" = "fedora" ] && repo="https://download.docker.com/linux/fedora/docker-ce.repo"
  sudo dnf config-manager --add-repo "$repo"
  sudo dnf -y install docker-ce docker-ce-cli containerd.io \
    docker-buildx-plugin docker-compose-plugin
}

case "${ID}:${ID_LIKE:-}" in
  debian:*|ubuntu:*|*:*debian*) install_apt ;;
  fedora:*|rhel:*|rocky:*|almalinux:*|*:*rhel*|*:*fedora*) install_dnf ;;
  *) echo "Unsupported distro '${ID}'. Install Docker manually: https://docs.docker.com/engine/install/"; exit 1 ;;
esac

sudo systemctl enable --now docker
sudo usermod -aG docker "$USER" || true

echo
echo "==> Installed: $(docker --version)"
echo "==> $(docker compose version)"
echo "==> Log out/in (or run 'newgrp docker') so group membership takes effect."
