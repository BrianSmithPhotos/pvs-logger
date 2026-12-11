#!/bin/sh
# Install and (re)start the pvs-logger LaunchAgents for the current user:
# the logger itself and the hourly NAS sync. Logs: ~/Library/Logs/pvs-logger*.log
set -eu
REPO=$(cd "$(dirname "$0")/.." && pwd)
DOMAIN="gui/$(id -u)"

for LABEL in photos.briansmith.pvs-logger photos.briansmith.pvs-logger.sync photos.briansmith.pvs-logger.serve; do
    DEST="$HOME/Library/LaunchAgents/$LABEL.plist"
    sed -e "s|__HOME__|$HOME|g" -e "s|__REPO__|$REPO|g" "$REPO/launchd/$LABEL.plist" > "$DEST"
    plutil -lint "$DEST"
    launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
    # bootout returns before a running job has stopped; bootstrapping too
    # early fails with "5: Input/output error", so wait for it to be gone.
    while launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1; do sleep 1; done
    launchctl bootstrap "$DOMAIN" "$DEST"
    echo "Installed $LABEL"
done
