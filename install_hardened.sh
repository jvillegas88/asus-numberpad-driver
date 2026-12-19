#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -eq 0 ]]; then
    echo "Run this script as your user, not with sudo."
    exit 1
fi

cd "$(dirname "$0")"

LAYOUT_NAME="${LAYOUT_NAME:-up5401ea}"
DECIMAL_SEPARATOR="${DECIMAL_SEPARATOR:-period}"
INSTALL_DIR=/usr/local/lib/asus-numberpad-driver
UDEV_RULES=/etc/udev/rules.d/70-asus-numberpad-driver.rules
CONFIG_DIR="$HOME/.config/asus-numberpad-driver"
SERVICE_DIR="$HOME/.config/systemd/user"
SERVICE_NAME=asus-numberpad-driver.service

if [[ ! -f "layouts/$LAYOUT_NAME.py" ]]; then
    echo "Unknown layout: $LAYOUT_NAME"
    exit 1
fi

if [[ "$DECIMAL_SEPARATOR" != period && "$DECIMAL_SEPARATOR" != comma ]]; then
    echo "DECIMAL_SEPARATOR must be period or comma"
    exit 1
fi

TOUCHPAD_BLOCK=$(awk -v RS= '/N: Name="(ASUE|ELAN|ASUP|ASUF|ASCP|ASCF)[^"]*Touchpad"/ && !/9008|9009/ { print; exit }' /proc/bus/input/devices)
TOUCHPAD_NAME=$(sed -n 's/^N: Name="\(.*\)"$/\1/p' <<<"$TOUCHPAD_BLOCK")
TOUCHPAD_PHYS=$(sed -n 's/^P: Phys=\(i2c-[^[:space:]]*\)$/\1/p' <<<"$TOUCHPAD_BLOCK")
TOUCHPAD_EVENT=$(grep -o 'event[0-9]\+' <<<"$TOUCHPAD_BLOCK" | head -1 || true)
TOUCHPAD_SYSFS=$(sed -n 's/^S: Sysfs=\(.*\)$/\1/p' <<<"$TOUCHPAD_BLOCK")
TOUCHPAD_HIDRAW=$(basename "$(ls -d /sys"$TOUCHPAD_SYSFS"/../../hidraw/hidraw* 2>/dev/null | head -1)" 2>/dev/null || true)

if [[ -z "$TOUCHPAD_NAME" || -z "$TOUCHPAD_PHYS" || -z "$TOUCHPAD_EVENT" ]]; then
    echo "No touchpad with NumberPad was found in /proc/bus/input/devices."
    exit 1
fi

echo "Touchpad: $TOUCHPAD_NAME ($TOUCHPAD_PHYS, $TOUCHPAD_EVENT, ${TOUCHPAD_HIDRAW:-no hidraw})"
echo "Layout: $LAYOUT_NAME, decimal separator: $DECIMAL_SEPARATOR"
echo

sudo apt-get install -y \
    python3-dbus python3-gi python3-libevdev python3-numpy python3-periphery \
    python3-pyasyncore python3-pyinotify python3-pywayland python3-systemd \
    python3-xkbcommon

sudo install -d -m 755 "$INSTALL_DIR" "$INSTALL_DIR/layouts"
sudo install -m 644 numberpad.py "$INSTALL_DIR/"
sudo install -m 644 layouts/*.py "$INSTALL_DIR/layouts/"
if [[ "$DECIMAL_SEPARATOR" == comma ]]; then
    sudo sed -i 's/"period"/"comma"/g' "$INSTALL_DIR/layouts/$LAYOUT_NAME.py"
fi
sudo python3 -m compileall -q "$INSTALL_DIR"

sudo tee "$UDEV_RULES" >/dev/null <<EOF
# Grants the user of the active local session access to the touchpad (evdev
# and hidraw) and to uinput, never to the keyboard.
SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="$TOUCHPAD_NAME", TAG+="uaccess"
SUBSYSTEM=="hidraw", KERNELS=="$TOUCHPAD_PHYS", TAG+="uaccess"
KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess", OPTIONS+="static_node=uinput"
EOF

TRIGGER_ARGS=(--sysname-match=uinput --sysname-match="$TOUCHPAD_EVENT")
if [[ -n "$TOUCHPAD_HIDRAW" ]]; then
    TRIGGER_ARGS+=(--sysname-match="$TOUCHPAD_HIDRAW")
fi
sudo modprobe uinput
sudo udevadm control --reload-rules
sudo udevadm trigger --action=change "${TRIGGER_ARGS[@]}"
sudo udevadm settle

mkdir -p "$CONFIG_DIR" "$SERVICE_DIR"
sed "s|@INSTALL_DIR@|$INSTALL_DIR|; s|@LAYOUT_NAME@|$LAYOUT_NAME|" \
    asus_numberpad_driver.hardened.service > "$SERVICE_DIR/$SERVICE_NAME"

systemctl --user daemon-reload
systemctl --user enable "$SERVICE_NAME"
systemctl --user restart "$SERVICE_NAME"

echo
echo "Installed. Check it with:"
echo "  systemctl --user status $SERVICE_NAME"
echo "  journalctl --user -u $SERVICE_NAME -f"
