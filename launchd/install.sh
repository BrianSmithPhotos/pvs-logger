#!/bin/sh
# Install and (re)start the pvs-logger LaunchAgent for the current user.
set -eu
LABEL=photos.briansmith.pvs-logger
REPO=$(cd "$(dirname "$0")/.." && pwd)
DEST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

sed -e "s|__HOME__|$HOME|g" -e "s|__REPO__|$REPO|g" "$REPO/launchd/$LABEL.plist" > "$DEST"
plutil -lint "$DEST"
launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
launchctl bootstrap "$DOMAIN" "$DEST"
echo "Installed $LABEL. Log: ~/Library/Logs/pvs-logger.log"
