#!/bin/bash
# ============================================================================
# Microchip FlexLM license daemon startup for VS Code dev containers.
#
# Adapted from the Libero Docker entrypoint.sh — VS Code replaces the
# container entrypoint, so the license daemon must be started separately.
#
# Called via postStartCommand (runs every time the container starts).
# Requires passwordless sudo (configured in the Dockerfile).
# ============================================================================
set -e

LIBERO_INSTALL_DIR=/usr/local/microchip/Libero_SoC_2025.2
LICENSE_DAEMON_DIR=$LIBERO_INSTALL_DIR/LicenseDaemons
LICENSE_FILE=/usr/local/microchip/license
LOG_FILE=/var/log/microchip/lmgrd.log

echo "[license-daemon] Initializing Microchip FlexLM license environment..."

# ── Early exit if no license file is mounted ─────────────────────────────────
if [ ! -f "$LICENSE_FILE" ]; then
    echo "[license-daemon] WARNING: No license file at $LICENSE_FILE — skipping daemon startup."
    echo "[license-daemon] Mount your license file or set LM_LICENSE_FILE manually."
    exit 0
fi

# ── Skip if already running ──────────────────────────────────────────────────
if pgrep -x lmgrd > /dev/null 2>&1; then
    echo "[license-daemon] lmgrd is already running — nothing to do."
    exit 0
fi

# ── Create flexlm service user (once) ───────────────────────────────────────
if ! id "flexlm" &>/dev/null; then
    sudo useradd -r -s /bin/false flexlm
    echo "[license-daemon] Created flexlm user."
fi

# ── Prepare temp dirs, logs, cgroup spoof ────────────────────────────────────
if [ ! -d "/usr/tmp" ]; then
    sudo ln -s /tmp /usr/tmp
fi
sudo mkdir -p /tmp/.flexlm /var/log/microchip /var/tmp
sudo chmod 1777 /tmp/.flexlm /var/tmp /tmp
sudo chown -R flexlm:flexlm /var/log/microchip
sudo touch "$LOG_FILE"
sudo chown flexlm:flexlm "$LOG_FILE"

# Generate a pristine cgroup file to spoof Docker detection by snpslmd.
echo "0::/user.slice/user-1000.slice/session-2.scope" | sudo tee /usr/tmp/fake_cgroup > /dev/null
sudo chmod 644 /usr/tmp/fake_cgroup

# ── Parse license SERVER line ────────────────────────────────────────────────
LICENSE_HOST=$(awk '/^SERVER/{print $2; exit}' "$LICENSE_FILE")
LICENSE_PORT=$(awk '/^SERVER/{print $4; exit}' "$LICENSE_FILE")
LICENSE_HOST=${LICENSE_HOST:-localhost}
LICENSE_PORT=${LICENSE_PORT:-1702}

echo "[license-daemon] Parsed license: ${LICENSE_PORT}@${LICENSE_HOST}"

# ── MAC address validation ───────────────────────────────────────────────────
LICENSE_MAC_RAW=$(awk '/^SERVER/{print tolower($3); exit}' "$LICENSE_FILE")
if [ -n "$LICENSE_MAC_RAW" ]; then
    LICENSE_MAC=$(echo "$LICENSE_MAC_RAW" | sed 's/\(..\)/\1:/g; s/:$//')
    CONTAINER_MACS=$(cat /sys/class/net/*/address 2>/dev/null | tr '[:upper:]' '[:lower:]')

    if ! echo "$CONTAINER_MACS" | grep -qF "$LICENSE_MAC"; then
        echo "==========================================================================="
        echo " ERROR: MAC address mismatch!"
        echo "==========================================================================="
        echo " License expects hostid: $LICENSE_MAC_RAW ($LICENSE_MAC)"
        echo " Container interfaces:   $(echo $CONTAINER_MACS | tr '\n' ' ')"
        echo ""
        echo " Fix: add to devcontainer.json runArgs:"
        echo "   \"--mac-address=$LICENSE_MAC\""
        echo "==========================================================================="
        exit 1
    fi
    echo "[license-daemon] MAC address verified: $LICENSE_MAC"
fi

# ── Start lmgrd ──────────────────────────────────────────────────────────────
echo "[license-daemon] Starting FlexNet license daemon (lmgrd)..."
sudo su -s /bin/bash flexlm -c "$LICENSE_DAEMON_DIR/lmgrd -c $LICENSE_FILE -l $LOG_FILE" &
sleep 3

# ── Verify it came up ───────────────────────────────────────────────────────
if pgrep -x lmgrd > /dev/null 2>&1; then
    echo "[license-daemon] lmgrd started successfully. Log: $LOG_FILE"
else
    echo "[license-daemon] ERROR: lmgrd failed to start. Log output:"
    cat "$LOG_FILE" 2>/dev/null || echo "(no log file)"
    exit 1
fi
