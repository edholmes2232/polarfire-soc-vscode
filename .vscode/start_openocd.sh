#!/bin/bash
# Start OpenOCD and wait for GDB port to be ready.
# Used as a preLaunchTask — exits 0 once OpenOCD is accepting GDB connections.

set -e

OPENOCD="/usr/local/microchip/SoftConsole-v2022.2/openocd/bin/openocd"
SCRIPTS="/usr/local/microchip/SoftConsole-v2022.2/openocd/share/openocd/scripts"
GDB_PORT=3333
TIMEOUT=30

# Kill any existing OpenOCD
pkill -x openocd 2>/dev/null || true
sleep 2  # FlashPro6 needs recovery time between sessions

# Fix hidraw device nodes (container may be missing them)
for dev in /sys/class/hidraw/hidraw*; do
    [ -e "$dev" ] || continue
    name=$(basename "$dev")
    if [ ! -e "/dev/$name" ]; then
        nums=$(cat "$dev/dev")
        major=${nums%%:*}
        minor=${nums##*:}
        sudo mknod "/dev/$name" c "$major" "$minor" 2>/dev/null || true
    fi
done
sudo chmod a+rw /dev/hidraw* 2>/dev/null || true

# Start OpenOCD in a NEW SESSION so it survives terminal cleanup.
# setsid detaches from the controlling terminal's process group.
cd "$SCRIPTS"
setsid "$OPENOCD" --command "set DEVICE MPFS" --file board/microsemi-riscv.cfg \
    > /tmp/openocd.log 2>&1 &
OPENOCD_PID=$!
echo "OpenOCD starting (PID $OPENOCD_PID)..."

# Wait for GDB port to actually accept TCP connections (not just listening)
for i in $(seq 1 $TIMEOUT); do
    sleep 1
    if ! kill -0 "$OPENOCD_PID" 2>/dev/null; then
        echo "ERROR: OpenOCD exited unexpectedly. Log:"
        tail -20 /tmp/openocd.log
        exit 1
    fi
    # Try an actual TCP connection, not just checking /proc/net/tcp
    if (echo "" | timeout 2 bash -c "cat > /dev/tcp/localhost/$GDB_PORT" 2>/dev/null); then
        echo "OpenOCD ready — GDB port $GDB_PORT accepting connections (PID $OPENOCD_PID)"
        tail -5 /tmp/openocd.log
        exit 0
    fi
done

echo "ERROR: Timed out waiting for OpenOCD on port $GDB_PORT. Log:"
tail -20 /tmp/openocd.log
kill "$OPENOCD_PID" 2>/dev/null || true
exit 1
