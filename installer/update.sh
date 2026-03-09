#!/bin/bash
#
# NoxOS Updater
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/NoxOS-org/public-page/main/installer/update.sh | sudo bash
#   wget -qO- https://raw.githubusercontent.com/NoxOS-org/public-page/main/installer/update.sh | sudo bash

set -e

GITHUB_ORG="NoxOS-org"
INSTALL_DIR="/usr/bin"
SYSTEMD_DIR="/usr/lib/systemd/system"
CONF_DIR="/etc/noxos"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

check_root() {
    [ "$EUID" -eq 0 ] || error "Run as root: sudo bash update.sh"
}

detect_arch() {
    case "$(uname -m)" in
        x86_64)        ARCH="amd64"  ;;
        aarch64)       ARCH="arm64"  ;;
        armv7l|armv6l) ARCH="arm-7"  ;;
        riscv64)       ARCH="riscv64";;
        *) error "Unsupported architecture: $(uname -m)" ;;
    esac
}

get_latest_version() {
    info "Fetching latest NoxOS version..."
    VERSION=$(curl -fsSL "https://api.github.com/repos/${GITHUB_ORG}/NoxOS-Core/releases/latest" \
        | grep '"tag_name"' | head -1 | sed 's/.*"tag_name": *"\([^"]*\)".*/\1/')
    [ -n "$VERSION" ] || error "Could not detect latest version."
    info "Updating to NoxOS ${VERSION}"
}

get_installed_version() {
    INSTALLED_VERSION=$(noxos --version 2>/dev/null | grep -oP 'v\d+\.\d+\.\d+' | head -1 || echo "unknown")
    info "Current version: ${INSTALLED_VERSION}"
}

stop_services() {
    info "Stopping NoxOS services..."
    local SERVICES=(
        noxos-app-management.service
        noxos-local-storage.service
        noxos-local-storage-first.service
        noxos.service
        noxos-user-service.service
        noxos-message-bus.service
        noxos-gateway.service
    )
    for SVC in "${SERVICES[@]}"; do
        systemctl stop "$SVC" 2>/dev/null || true
    done
}

install_go_service() {
    local REPO="$1"
    local ARCHIVE_PREFIX="$2"
    local BINARY_NAME="$3"

    local TARBALL="linux-${ARCH}-${ARCHIVE_PREFIX}-${VERSION}.tar.gz"
    local URL="https://github.com/${GITHUB_ORG}/${REPO}/releases/download/${VERSION}/${TARBALL}"
    local WORKDIR="${TMPDIR_BASE}/${ARCHIVE_PREFIX}"

    mkdir -p "$WORKDIR"
    info "  ↓ ${TARBALL}"
    curl -fsSL "$URL" -o "${WORKDIR}/${TARBALL}" \
        || error "Failed to download ${URL}"

    tar -xzf "${WORKDIR}/${TARBALL}" -C "$WORKDIR"

    local BINARY_FILE
    BINARY_FILE=$(find "$WORKDIR" -maxdepth 1 -type f -executable | head -1)
    [ -n "$BINARY_FILE" ] || error "No binary found in ${TARBALL}"

    install -m 755 "$BINARY_FILE" "${INSTALL_DIR}/${BINARY_NAME}"
    info "  ✓ ${BINARY_NAME} updated"

    # Update sysroot files (service files, configs) — skip existing user configs
    if [ -d "${WORKDIR}/build/sysroot" ]; then
        # Copy everything except existing conf files (preserve user customizations)
        rsync -a --exclude='*.conf' --exclude='*.ini' \
            "${WORKDIR}/build/sysroot/." / 2>/dev/null \
            || cp -ra "${WORKDIR}/build/sysroot/." /
        info "  ✓ system files updated"
    fi
}

start_services() {
    info "Reloading and starting services..."
    systemctl daemon-reload

    local SERVICES=(
        noxos-gateway.service
        noxos-message-bus.service
        noxos-user-service.service
        noxos-local-storage-first.service
        noxos-local-storage.service
        noxos.service
        noxos-app-management.service
    )
    for SVC in "${SERVICES[@]}"; do
        if [ -f "${SYSTEMD_DIR}/${SVC}" ]; then
            systemctl start "$SVC" 2>/dev/null || warn "Failed to start ${SVC}"
        fi
    done
}

# ── main ──────────────────────────────────────────────────────────────────────

check_root
detect_arch
get_latest_version
get_installed_version

if [ "$INSTALLED_VERSION" = "$VERSION" ]; then
    info "NoxOS ${VERSION} is already up to date."
    exit 0
fi

TMPDIR_BASE=$(mktemp -d)
trap 'rm -rf "$TMPDIR_BASE"' EXIT

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║   Updating NoxOS ${INSTALLED_VERSION} → ${VERSION}   ║"
echo "╚══════════════════════════════════════════════╝"
echo ""

stop_services

SERVICES=(
    "NoxOS-Gateway:noxos-gateway:noxos-gateway"
    "NoxOS-MessageBus:noxos-message-bus:noxos-message-bus"
    "NoxOS-UserService:noxos-user-service:noxos-user-service"
    "NoxOS-Core:noxos-core:noxos"
    "NoxOS-LocalStorage:noxos-local-storage:noxos-local-storage"
    "NoxOS-AppManagement:noxos-app-management:noxos-app-management"
    "NoxOS-CLI:noxos-cli:noxos-cli"
)

for SERVICE_DEF in "${SERVICES[@]}"; do
    IFS=':' read -r REPO ARCHIVE_PREFIX BINARY_NAME <<< "$SERVICE_DEF"
    info "Updating ${REPO}..."
    install_go_service "$REPO" "$ARCHIVE_PREFIX" "$BINARY_NAME"
done

# Update UI
info "Updating NoxOS UI..."
UI_TARBALL="linux-all-noxos-ui-${VERSION}.tar.gz"
UI_URL="https://github.com/${GITHUB_ORG}/NoxOS-UI/releases/download/${VERSION}/${UI_TARBALL}"
UI_WORKDIR="${TMPDIR_BASE}/noxos-ui"
mkdir -p "$UI_WORKDIR"
if curl -fsSL "$UI_URL" -o "${UI_WORKDIR}/${UI_TARBALL}" 2>/dev/null; then
    tar -xzf "${UI_WORKDIR}/${UI_TARBALL}" -C "$UI_WORKDIR"
    [ -d "${UI_WORKDIR}/build/sysroot" ] && cp -ra "${UI_WORKDIR}/build/sysroot/." /
    info "  ✓ NoxOS UI updated"
else
    warn "UI download failed — skipping UI update"
fi

# Update AppStore
info "Updating NoxOS AppStore..."
STORE_TARBALL="linux-all-appstore-${VERSION}.tar.gz"
STORE_URL="https://github.com/${GITHUB_ORG}/NoxOS-AppStore/releases/download/${VERSION}/${STORE_TARBALL}"
STORE_WORKDIR="${TMPDIR_BASE}/noxos-appstore"
mkdir -p "$STORE_WORKDIR"
if curl -fsSL "$STORE_URL" -o "${STORE_WORKDIR}/${STORE_TARBALL}" 2>/dev/null; then
    tar -xzf "${STORE_WORKDIR}/${STORE_TARBALL}" -C "$STORE_WORKDIR"
    [ -d "${STORE_WORKDIR}/build/sysroot" ] && cp -ra "${STORE_WORKDIR}/build/sysroot/." /
    info "  ✓ AppStore updated"
else
    warn "AppStore download failed — skipping AppStore update"
fi

start_services

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║   NoxOS updated to ${VERSION} successfully!   ║"
echo "╚══════════════════════════════════════════════╝"
echo ""
