#!/usr/bin/env bash
set -euo pipefail

if command -v noxos-uninstall >/dev/null 2>&1; then
  if [[ "${EUID}" -ne 0 ]]; then
    sudo noxos-uninstall
  else
    noxos-uninstall
  fi
else
  echo "noxos-uninstall command not found."
  echo "Install NoxOS first or run service cleanup manually."
  exit 1
fi
