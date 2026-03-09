#!/bin/bash
#
# NoxOS Uninstaller
#
# Usage:  noxos-uninstall
#   (this script is installed to /usr/bin/noxos-uninstall by the installer)

set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }

[ "$EUID" -eq 0 ] || { echo "Run as root: sudo noxos-uninstall"; exit 1; }

command -v noxos &>/dev/null || { echo "NoxOS is not installed."; exit 1; }

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║            NoxOS Uninstaller                 ║"
echo "╚══════════════════════════════════════════════╝"
echo ""

read -r -p "This will stop and remove NoxOS. Continue? [y/N] " CONFIRM
[[ "$CONFIRM" =~ ^[Yy]$ ]] || { echo "Cancelled."; exit 0; }

# Containers
read -r -p "Stop and remove all Docker containers? [y/N] " RM_CONTAINERS
if [[ "$RM_CONTAINERS" =~ ^[Yy]$ ]]; then
    info "Stopping containers..."
    docker stop "$(docker ps -aq)" 2>/dev/null || true
    docker rm   "$(docker ps -aq)" 2>/dev/null || true
    read -r -p "Remove all Docker images too? [y/N] " RM_IMAGES
    if [[ "$RM_IMAGES" =~ ^[Yy]$ ]]; then
        docker rmi "$(docker images -q)" 2>/dev/null || true
    fi
fi

# Stop and disable all services
SERVICES=(
    noxos-app-management.service
    noxos-local-storage.service
    noxos-local-storage-first.service
    noxos.service
    noxos-user-service.service
    noxos-message-bus.service
    noxos-gateway.service
)
info "Stopping and disabling services..."
for SVC in "${SERVICES[@]}"; do
    systemctl disable --now "$SVC" 2>/dev/null || true
done

# Remove service files
info "Removing service files..."
for SVC in "${SERVICES[@]}"; do
    rm -f "/usr/lib/systemd/system/${SVC}" \
          "/lib/systemd/system/${SVC}" \
          "/etc/systemd/system/${SVC}" 2>/dev/null || true
done
systemctl daemon-reload

# Remove binaries
info "Removing binaries..."
BINARIES=(noxos noxos-gateway noxos-app-management noxos-local-storage
          noxos-message-bus noxos-user-service noxos-cli)
for BIN in "${BINARIES[@]}"; do
    rm -f "/usr/bin/${BIN}" 2>/dev/null || true
done

# Remove shared scripts
info "Removing shared files..."
rm -rf /usr/share/noxos

# Config
read -r -p "Remove config files (/etc/noxos)? [y/N] " RM_CONF
if [[ "$RM_CONF" =~ ^[Yy]$ ]]; then
    rm -rf /etc/noxos
    info "Config removed."
fi

# Data
read -r -p "Remove all NoxOS data (/var/lib/noxos)? [y/N] " RM_DATA
if [[ "$RM_DATA" =~ ^[Yy]$ ]]; then
    rm -rf /var/lib/noxos /var/log/noxos /var/run/noxos
    info "Data removed."
fi

# Web UI
rm -rf /var/lib/noxos/www 2>/dev/null || true

# Remove self
rm -f /usr/bin/noxos-uninstall

echo ""
echo "NoxOS has been uninstalled."
echo ""
