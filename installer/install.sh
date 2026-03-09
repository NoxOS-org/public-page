#!/bin/bash
#
# NoxOS Installer
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/NoxOS-org/public-page/main/installer/install.sh | sudo bash
#   wget -qO- https://raw.githubusercontent.com/NoxOS-org/public-page/main/installer/install.sh | sudo bash

set -e

GITHUB_ORG="NoxOS-org"
INSTALL_DIR="/usr/bin"
SYSTEMD_DIR="/usr/lib/systemd/system"
CONF_DIR="/etc/noxos"
SHARE_DIR="/usr/share/noxos"
VAR_DIR="/var/lib/noxos"
RUN_DIR="/var/run/noxos"
LOG_DIR="/var/log/noxos"

# ── helpers ──────────────────────────────────────────────────────────────────

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

check_root() {
    [ "$EUID" -eq 0 ] || error "Run as root: sudo bash install.sh"
}

detect_arch() {
    case "$(uname -m)" in
        x86_64)        ARCH="amd64"  ;;
        aarch64)       ARCH="arm64"  ;;
        armv7l|armv6l) ARCH="arm-7"  ;;
        riscv64)       ARCH="riscv64";;
        *) error "Unsupported architecture: $(uname -m)" ;;
    esac
    info "Architecture: $ARCH"
}

get_latest_version() {
    info "Fetching latest NoxOS version..."
    VERSION=$(curl -fsSL "https://api.github.com/repos/${GITHUB_ORG}/NoxOS-Core/releases/latest" \
        | grep '"tag_name"' | head -1 | sed 's/.*"tag_name": *"\([^"]*\)".*/\1/')
    [ -n "$VERSION" ] || error "Could not detect latest version. Ensure NoxOS-Core has a GitHub Release."
    info "Installing NoxOS ${VERSION}"
}

install_docker() {
    if command -v docker &>/dev/null; then
        info "Docker already installed: $(docker --version)"
        return
    fi
    info "Installing Docker..."
    curl -fsSL https://get.docker.com | sh
    systemctl enable --now docker
    info "Docker installed."
}

# ── service installer ─────────────────────────────────────────────────────────
# Args: REPO  ARCHIVE_PREFIX  BINARY_NAME
#   e.g. NoxOS-Core  noxos-core  noxos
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

    # The binary is the only executable at the archive root
    local BINARY_FILE
    BINARY_FILE=$(find "$WORKDIR" -maxdepth 1 -type f -executable | head -1)
    [ -n "$BINARY_FILE" ] || error "No binary found in ${TARBALL}"

    install -m 755 "$BINARY_FILE" "${INSTALL_DIR}/${BINARY_NAME}"
    info "  ✓ ${BINARY_NAME} → ${INSTALL_DIR}/${BINARY_NAME}"

    # Overlay sysroot onto /
    if [ -d "${WORKDIR}/build/sysroot" ]; then
        cp -ra "${WORKDIR}/build/sysroot/." /
        info "  ✓ system files installed"
    fi
}

# ── main ──────────────────────────────────────────────────────────────────────

check_root
detect_arch
get_latest_version

TMPDIR_BASE=$(mktemp -d)
trap 'rm -rf "$TMPDIR_BASE"' EXIT

echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║         NoxOS Installer ${VERSION}          ║"
echo "╚══════════════════════════════════════════════╝"
echo ""

install_docker

# ── Go services (install in dependency order) ─────────────────────────────────
info "Installing NoxOS services..."

# Format: "REPO:ARCHIVE_PREFIX:BINARY_NAME"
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
    info "Installing ${REPO}..."
    install_go_service "$REPO" "$ARCHIVE_PREFIX" "$BINARY_NAME"
done

# ── UI ────────────────────────────────────────────────────────────────────────
info "Installing NoxOS UI..."
UI_TARBALL="linux-all-noxos-ui-${VERSION}.tar.gz"
UI_URL="https://github.com/${GITHUB_ORG}/NoxOS-UI/releases/download/${VERSION}/${UI_TARBALL}"
UI_WORKDIR="${TMPDIR_BASE}/noxos-ui"
mkdir -p "$UI_WORKDIR"
curl -fsSL "$UI_URL" -o "${UI_WORKDIR}/${UI_TARBALL}" \
    || warn "UI download failed — continuing without UI"
if [ -f "${UI_WORKDIR}/${UI_TARBALL}" ]; then
    tar -xzf "${UI_WORKDIR}/${UI_TARBALL}" -C "$UI_WORKDIR"
    [ -d "${UI_WORKDIR}/build/sysroot" ] && cp -ra "${UI_WORKDIR}/build/sysroot/." /
    info "  ✓ NoxOS UI installed"
fi

# ── AppStore ──────────────────────────────────────────────────────────────────
info "Installing NoxOS AppStore..."
STORE_TARBALL="linux-all-appstore-${VERSION}.tar.gz"
STORE_URL="https://github.com/${GITHUB_ORG}/NoxOS-AppStore/releases/download/${VERSION}/${STORE_TARBALL}"
STORE_WORKDIR="${TMPDIR_BASE}/noxos-appstore"
mkdir -p "$STORE_WORKDIR"
curl -fsSL "$STORE_URL" -o "${STORE_WORKDIR}/${STORE_TARBALL}" \
    || warn "AppStore download failed — continuing without AppStore"
if [ -f "${STORE_WORKDIR}/${STORE_TARBALL}" ]; then
    tar -xzf "${STORE_WORKDIR}/${STORE_TARBALL}" -C "$STORE_WORKDIR"
    [ -d "${STORE_WORKDIR}/build/sysroot" ] && cp -ra "${STORE_WORKDIR}/build/sysroot/." /
    info "  ✓ AppStore installed"
fi

# ── Create runtime directories ────────────────────────────────────────────────
info "Creating runtime directories..."
mkdir -p "$VAR_DIR" "$RUN_DIR" "$LOG_DIR" "$CONF_DIR"

# Copy config samples for any service that doesn't have a config yet
for SAMPLE in "${CONF_DIR}"/*.sample 2>/dev/null; do
    [ -f "$SAMPLE" ] || continue
    CONF="${SAMPLE%.sample}"
    if [ ! -f "$CONF" ]; then
        cp "$SAMPLE" "$CONF"
        info "  Config created: $CONF"
    fi
done

# ── Install noxos-uninstall command ──────────────────────────────────────────
info "Installing noxos-uninstall..."
curl -fsSL "https://raw.githubusercontent.com/${GITHUB_ORG}/public-page/main/installer/uninstall.sh" \
    -o /usr/bin/noxos-uninstall \
    || warn "Could not download uninstall script; skipping"
[ -f /usr/bin/noxos-uninstall ] && chmod +x /usr/bin/noxos-uninstall

# ── Systemd ───────────────────────────────────────────────────────────────────
info "Configuring systemd services..."
systemctl daemon-reload

ENABLE_ORDER=(
    noxos-gateway.service
    noxos-message-bus.service
    noxos-user-service.service
    noxos-local-storage-first.service
    noxos-local-storage.service
    noxos.service
    noxos-app-management.service
)

for SVC in "${ENABLE_ORDER[@]}"; do
    if [ -f "${SYSTEMD_DIR}/${SVC}" ]; then
        systemctl enable "$SVC" 2>/dev/null || warn "Could not enable ${SVC}"
    fi
done

info "Starting services..."
for SVC in "${ENABLE_ORDER[@]}"; do
    if [ -f "${SYSTEMD_DIR}/${SVC}" ]; then
        systemctl start "$SVC" 2>/dev/null || warn "Could not start ${SVC} (check: systemctl status ${SVC})"
    fi
done

# ── Done ──────────────────────────────────────────────────────────────────────
IP=$(hostname -I 2>/dev/null | awk '{print $1}')
echo ""
echo "╔══════════════════════════════════════════════╗"
echo "║    NoxOS ${VERSION} installed successfully!    ║"
echo "║                                              ║"
echo "║    Open your browser:  http://${IP:-<server-ip>}    ║"
echo "║    To update:          noxos-update          ║"
echo "║    To uninstall:       noxos-uninstall       ║"
echo "╚══════════════════════════════════════════════╝"
echo ""
