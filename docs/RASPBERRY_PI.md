# Raspberry Pi

A Raspberry Pi 3 Model B with a Sense HAT, set up on 2026-12-30. It runs a trial
copy of the logger next to the Mac's, and shows live solar power on its display.
The Mac is still the main logger, and backs up the Pi's readings every hour.

In the commands below, replace `<user>`, `<pi-address>` and `<router-address>`.

## Hardware

- Power: a good 5 V, 2.5 A micro-USB supply and a short, thick cable. A NAS USB
  port was not enough. `vcgencmd get_throttled` should print `0x0`.
- Storage: a memory card is enough. The Pi writes about 0.3 GB a day (454 MB in
  34 hours, measured 2027-01-01), so a 128 GB card is filled about once a year.
  When replacing it, choose a "High Endurance" card. A thumb drive is no better.
- Any card can fail suddenly, so the readings are backed up: see Backup.

## Operating system

Raspberry Pi OS Lite (64-bit), written with Raspberry Pi Imager. Set there:
hostname `solarpi`, user, Wi-Fi (2.4 GHz only on a Pi 3), time zone, SSH on.

```sh
ssh-copy-id -i ~/.ssh/id_ed25519.pub <user>@solarpi.local   # on the Mac
```

## Fixed address

Set on the Pi, outside the range the router hands out. A reservation in the
router did not work: it kept renewing the Pi's old address.

```sh
C=$(nmcli -g GENERAL.CONNECTION dev show wlan0)
sudo nmcli connection modify "$C" ipv4.method manual \
  ipv4.addresses <pi-address>/24 ipv4.gateway <router-address> ipv4.dns <router-address>
sudo reboot
```

To undo: `ipv4.method auto ipv4.addresses "" ipv4.gateway "" ipv4.dns ""`.

A Wi-Fi extender replaces a device's hardware address with its own, so the
router's device list can name the wrong device. Use `solarpi.local`.

## Solar logger

On the Pi, install uv and make the folders:

```sh
curl -LsSf https://astral.sh/uv/install.sh | sh
mkdir -p ~/pvs-logger ~/.config/systemd/user
```

From this repo on the Mac, copy the code (repeat this to update it):

```sh
rsync -a --exclude __pycache__ pyproject.toml uv.lock README.md .python-version src pi <user>@solarpi.local:pvs-logger/
rsync -a systemd/ <user>@solarpi.local:.config/systemd/user/
```

Create `~/pvs-logger/.env` on the Pi with `PVS_HOST`, `PVS_SN`, `WEATHER_LAT`,
`WEATHER_LON` and `PVS_DATA_DIR="~/.local/share/pvs-logger"`, then:

```sh
chmod 600 ~/pvs-logger/.env
cd ~/pvs-logger && ~/.local/bin/uv sync --frozen --no-dev
systemctl --user daemon-reload
systemctl --user enable --now pvs-logger
sudo loginctl enable-linger $USER    # start at boot, without a login
```

## Sense HAT display

```sh
sudo apt install sense-hat
systemctl --user enable --now sense-panel
```

`pi/sense_panel.py` runs on the system Python, because the `sense_hat` library
comes from apt. It reads the logger's files, so it adds no load on the PVS.

| Display | Meaning |
|---|---|
| Yellow, left | Solar power |
| Blue, right | House use |
| Bottom row green / red / dark | Exporting / importing / balanced |
| Dim amber number | Night: approximate room temperature, F |
| One purple corner light | No solar reading for 5 minutes |

Each light is 1/8 kW, a row is 0.5 kW, and a full bar is 3.5 kW or more.

**Temperature.** The sensor sits above the warm Pi and reads 17.9 F high
(`OFFSET_F`). That was measured at 66.5 F and agreed with a thermometer again at
67.5 F that night. Only raw values are logged, so a new offset also works on old
data. Measure again if the Pi moves: sensor temperature minus thermometer.

`ROTATION` turns the picture; 180 suits the power cable at the top.

## Backup

The Mac's hourly job, `launchd/sync-to-nas.sh`, fetches the Pi's readings into
`solarpi/` in its own data folder, then copies everything to the NAS. Files are
never deleted from either copy. It runs only while the Mac is awake.

It uses the same key as the NAS copy, which has no passphrase, so the Pi limits
that key to reading the data folder. One line in `~/.ssh/authorized_keys` on the Pi:

```
restrict,command="/usr/bin/rrsync -ro /home/<user>/.local/share/pvs-logger" ssh-ed25519 <public key> pvs-backup-read-only
```

Turn it on in the Mac's `.env` (`/` means that data folder):

```
PI_RSYNC_SRC="<user>@solarpi.local:/"
```

Check: `tail ~/Library/Logs/pvs-logger-sync.log` on the Mac should show
`fetched from Pi` and `synced to NAS` every hour. To restore, copy the files back
with your normal login.

## Automatic updates

```sh
sudo apt update && sudo apt install -y unattended-upgrades
sudo tee /etc/apt/apt.conf.d/52solarpi-upgrades >/dev/null <<'EOF'
// Check for and install updates every day.
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
// Security updates are included by default; add Debian's other fixes and Raspberry Pi's own.
Unattended-Upgrade::Origins-Pattern {
  "origin=Debian,codename=${distro_codename}-updates";
  "origin=Raspberry Pi Foundation,codename=${distro_codename}";
};
// Restart only when an update needs it.
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "03:30";
EOF
sudo unattended-upgrade --dry-run --debug    # installs nothing
```

Updates install between about 6 and 7 am; a restart, if needed, waits for the
next 3:30 am. To turn this off, delete that file.

About once a month, catch anything held back:

```sh
sudo apt update && sudo apt full-upgrade
```

Do not use `rpi-update`: it installs test versions. For a new major version,
reinstall from a fresh image.

## Checks

```sh
systemctl --user status pvs-logger sense-panel
journalctl _SYSTEMD_USER_UNIT=pvs-logger.service -f    # logs are lost on restart
tail -n 3 ~/.local/share/pvs-logger/system/$(date +%F).csv
tail -n 3 ~/.local/share/pvs-logger/indoor/$(date +%F).csv
vcgencmd get_throttled                                  # power: 0x0 is good
sudo tail -20 /var/log/unattended-upgrades/unattended-upgrades.log
```

`indoor/<date>.csv` holds one row a minute: two temperature sensors and the
processor (C), humidity (%) and pressure (mb). Humidity is measured in the
warmed air by the board, so it is not the room's humidity.

## Post-quantum encryption (checked 2026-12-31)

| Connection | Post-quantum key exchange |
|---|---|
| Mac to Pi, SSH | Yes |
| Tailscale | Yes, when both devices run 1.106 or later |
| NAS web page | No, waiting for Synology |
| NAS SSH | Not tested; OpenSSH 8.2 is too old to use it by default |
| PVS6 | No |

The ones without it stay on the home network.

## Still to do

- Compare the Pi's readings with the Mac's after a day or two.
- A backup that does not need the Mac awake, before the Pi becomes the main logger.
- Flight tracking, once the receiver arrives; then measure the writes again.
- The rest of step 10 in [PLAN.md](PLAN.md).
