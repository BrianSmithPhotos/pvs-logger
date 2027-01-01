#!/bin/sh
# Fetch the Raspberry Pi's CSVs into solarpi/, then copy all local CSVs to the
# NAS over SSH. Copy only: never deletes on the NAS.
# SSH, not the SMB mount: macOS privacy (TCC Network Volumes) blocks launchd
# jobs from mounted shares. If the NAS is off this run fails; the next catches up.
set -eu
REPO=$(cd "$(dirname "$0")/.." && pwd)
set -a; . "$REPO/.env"; set +a

SRC=$(eval echo "$PVS_DATA_DIR")   # expand the leading ~
KEY="$HOME/.ssh/pvs_rsync_ed25519"
# Own key without a passphrase: nobody is there to unlock one.
# BatchMode: never wait for a password prompt that nobody can answer.
SSH="ssh -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=10 -i $KEY"

# A separate folder, so the Pi's readings never mix with the Mac's own.
# If the Pi is off, say so and carry on: the NAS copy must still run.
if [ -n "${PI_RSYNC_SRC:-}" ]; then
    rsync -rt -e "$SSH" "$PI_RSYNC_SRC" "$SRC/solarpi/" \
        && echo "$(date '+%F %T') fetched from Pi" \
        || echo "$(date '+%F %T') Pi copy failed"
fi

# -rt not -a: Synology shares do not keep Unix owners or permissions.
rsync -rt --exclude .DS_Store -e "$SSH" "$SRC/" "$NAS_RSYNC_DEST"
echo "$(date '+%F %T') synced to NAS"
