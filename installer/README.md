# NoxOS Installer Scripts

This folder contains installation scripts for test runs from the `public-page` repo.

## Files

- `install.sh`: full installer for NoxOS services from GitHub releases
- `installer.sh`: alias for `install.sh`
- `update.sh`: re-runs install flow (or uses `NOXOS_INSTALLER_URL` if provided)
- `uninstall.sh`: runs `noxos-uninstall` if available

## Quick Test

```bash
cd installer
chmod +x *.sh
sudo ./install.sh
```

Optional version pin:

```bash
NOXOS_VERSION=v0.4.16 sudo ./install.sh
```
