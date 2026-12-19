#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "Run this script as your user, not with sudo."
    exit 1
fi

INSTALL_DIR=/usr/local/lib/asus-numberpad-driver
UDEV_RULES=/etc/udev/rules.d/70-asus-numberpad-driver.rules
SERVICE_DIR="$HOME/.config/systemd/user"
SERVICE_NAME=asus-numberpad-driver.service

systemctl --user disable --now "$SERVICE_NAME" 2>/dev/null || true
rm -f "$SERVICE_DIR/$SERVICE_NAME"
systemctl --user daemon-reload

sudo rm -f "$UDEV_RULES"
sudo udevadm control --reload-rules

sudo rm -rf "$INSTALL_DIR"

echo "Uninstalled. Reboot to drop the device access already granted to this session."
echo "The config in ~/.config/asus-numberpad-driver and the Debian packages were kept."
