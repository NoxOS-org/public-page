#!/usr/bin/env bash
set -euo pipefail

# Update by re-running installer.
if [[ -n "${NOXOS_INSTALLER_URL:-}" ]]; then
  bash -c "$(curl -fsSL "${NOXOS_INSTALLER_URL}")"
else
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -f "${SCRIPT_DIR}/install.sh" ]]; then
    bash "${SCRIPT_DIR}/install.sh"
  else
    bash -c "$(curl -fsSL https://raw.githubusercontent.com/Nox-OS/get/main/install.sh)"
  fi
fi
