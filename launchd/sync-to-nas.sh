#!/bin/sh
# Copy the local CSVs to the NAS over SSH. Copy only: never deletes on the NAS.
# SSH, not the SMB mount: macOS privacy (TCC Network Volumes) blocks launchd
# jobs from mounted shares. If the NAS is off this run fails; the next catches up.
set -eu
REPO=$(cd "$(dirname "$0")/.." && pwd)
set -a; . "$REPO/.env"; set +a

SRC=$(eval echo "$PVS_DATA_DIR")   # expand the leading ~
KEY="$HOME/.ssh/pvs_rsync_ed25519"

# BatchMode: never wait for a password prompt that nobody can answer.
# -rt not -a: Synology shares do not keep Unix owners or permissions.
rsync -rt --exclude .DS_Store \
    -e "ssh -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=10 -i $KEY" \
    "$SRC/" "$NAS_RSYNC_DEST"
echo "$(date '+%F %T') synced to NAS"
