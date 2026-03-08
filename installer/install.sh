#!/usr/bin/env bash
set -euo pipefail

# NoxOS multi-repo installer (test-ready copy).
# Can be run locally or served from this repo.

if [[ "${EUID}" -ne 0 ]]; then
  SUDO="sudo"
else
  SUDO=""
fi

ORG="${NOXOS_GH_ORG:-NoxOS-org}"
VERSION="${NOXOS_VERSION:-latest}" # e.g. v0.4.5 or "latest"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

detect_arch() {
  case "$(uname -m)" in
    x86_64|amd64) echo "amd64" ;;
    aarch64|arm64) echo "arm64" ;;
    armv7l|armv7|armhf) echo "arm-7" ;;
    riscv64) echo "riscv64" ;;
    *)
      echo "Unsupported architecture: $(uname -m)" >&2
      exit 1
      ;;
  esac
}

ARCH="$(detect_arch)"

components=(
  "NoxOS-Gateway:noxos-gateway"
  "NoxOS-UserService:noxos-user-service"
  "NoxOS-LocalStorage:noxos-local-storage"
  "NoxOS-MessageBus:noxos-message-bus"
  "NoxOS-AppManagement:noxos-app-management"
  "NoxOS-Core:noxos"
)

get_tag() {
  local repo="$1"
  if [[ "${VERSION}" != "latest" ]]; then
    echo "${VERSION}"
    return
  fi

  curl -fsSL "https://api.github.com/repos/${ORG}/${repo}/releases/latest" \
    | sed -n 's/.*"tag_name":[[:space:]]*"\([^"]*\)".*/\1/p' \
    | head -n1
}

download_and_extract_component() {
  local repo="$1"
  local project="$2"
  local tag version_no_v asset url archive_dir

  tag="$(get_tag "${repo}")"
  if [[ -z "${tag}" ]]; then
    echo "Failed to resolve release tag for ${repo}" >&2
    exit 1
  fi

  version_no_v="${tag#v}"
  asset="linux-${ARCH}-${project}-v${version_no_v}.tar.gz"
  url="https://github.com/${ORG}/${repo}/releases/download/${tag}/${asset}"
  archive_dir="${TMP_DIR}/${repo}"

  mkdir -p "${archive_dir}"
  echo "Downloading ${repo} (${tag})..."
  curl -fL "${url}" -o "${archive_dir}/${asset}"
  tar -xzf "${archive_dir}/${asset}" -C "${archive_dir}"

  if [[ ! -d "${archive_dir}/build/sysroot" ]]; then
    echo "Missing build/sysroot in ${repo} archive (${asset})" >&2
    exit 1
  fi

  echo "Installing ${repo} files..."
  ${SUDO} rsync -a "${archive_dir}/build/sysroot/" "/"

  if [[ -f "${archive_dir}/build/scripts/setup/script.d/03-setup-noxos.sh" ]]; then
    echo "Running NoxOS setup..."
    ${SUDO} bash "${archive_dir}/build/scripts/setup/script.d/03-setup-noxos.sh"
  fi
}

main() {
  command -v curl >/dev/null || { echo "curl is required"; exit 1; }
  command -v tar >/dev/null || { echo "tar is required"; exit 1; }
  command -v rsync >/dev/null || { echo "rsync is required"; exit 1; }

  for item in "${components[@]}"; do
    repo="${item%%:*}"
    project="${item##*:}"
    download_and_extract_component "${repo}" "${project}"
  done

  echo "Reloading systemd..."
  ${SUDO} systemctl daemon-reload
  echo "Enabling and starting NoxOS services..."
  ${SUDO} systemctl enable --now \
    noxos-gateway.service \
    noxos-user-service.service \
    noxos-local-storage.service \
    noxos-message-bus.service \
    noxos-app-management.service \
    noxos.service

  echo "NoxOS installation complete."
}

main "$@"
