#!/usr/bin/env bash
# System-level setup for a Coral/Babymega Chromebook running Debian 13 + XFCE,
# replicating what was done by hand on Daero (see daero notes in README).
#
#   sudo bash ~/dotfiles/system/setup-system.sh --hostname NAME [--nas] [--extras]
#
#   --hostname NAME  set the machine's hostname (prompted if omitted)
#   --nas            add the NAS CIFS automounts listed in system/nas.conf
#                    (private, not in git) to /etc/fstab and prompt for the NAS username/password (stored root-only)
#   --extras         also install dev/hobby tools (nodejs, npm, stockfish, gh)
#
# Safe to re-run: every step checks before changing anything.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run with sudo."; exit 1; }

NEW_HOSTNAME="" ; WANT_NAS=0 ; WANT_EXTRAS=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --hostname) NEW_HOSTNAME="$2"; shift 2 ;;
    --nas)      WANT_NAS=1; shift ;;
    --extras)   WANT_EXTRAS=1; shift ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done
TARGET_USER="${SUDO_USER:-$(logname)}"
TARGET_UID="$(id -u "$TARGET_USER")"; TARGET_GID="$(id -g "$TARGET_USER")"

grep -q 'VERSION_CODENAME=trixie' /etc/os-release || \
  echo "!! Warning: this isn't Debian 13 (trixie); continuing anyway."

step() { echo; echo "==> $*"; }

# ---------------------------------------------------------------- hostname
if [[ -z "$NEW_HOSTNAME" ]]; then
  read -rp "Hostname for this machine (currently $(hostname)): " NEW_HOSTNAME
fi
if [[ -n "$NEW_HOSTNAME" && "$NEW_HOSTNAME" != "$(hostname)" ]]; then
  step "Setting hostname to $NEW_HOSTNAME"
  OLD="$(hostname)"
  hostnamectl set-hostname "$NEW_HOSTNAME"
  sed -i "s/\b$OLD\b/$NEW_HOSTNAME/g" /etc/hosts
fi

# ---------------------------------------------------------------- packages
step "Installing base packages (firmware, hardening, desktop extras)"
apt-get update -q
apt-get install -y \
  firmware-intel-graphics firmware-intel-sound firmware-sof-signed \
  firmware-iwlwifi firmware-realtek intel-microcode \
  zram-tools ufw unattended-upgrades apt-listchanges lm-sensors \
  cifs-utils curl wget git htop vim geany \
  xfce4-goodies arc-theme papirus-icon-theme elementary-xfce-icon-theme \
  python3-pip python3-venv
if [[ $WANT_EXTRAS -eq 1 ]]; then
  apt-get install -y nodejs npm stockfish gh
fi

# ---------------------------------------------------------------- speakers
step "Building the missing speaker driver (snd-soc-avs-max98357a, via DKMS)"
sh "$(dirname "$(readlink -f "$0")")/avs-max98357a-dkms/install.sh"

# ---------------------------------------------------------------- brave
step "Installing Brave (only browser; Firefox gets removed below)"
if [[ ! -f /etc/apt/sources.list.d/brave-browser-release.sources ]]; then
  curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg \
    https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
  cat > /etc/apt/sources.list.d/brave-browser-release.sources <<'SRC'
Types: deb
URIs: https://brave-browser-apt-release.s3.brave.com
Suites: stable
Components: main
Architectures: amd64 arm64
Signed-By: /usr/share/keyrings/brave-browser-archive-keyring.gpg
SRC
  apt-get update -q
fi
apt-get install -y brave-browser

# ---------------------------------------------------------------- debloat
step "Removing Firefox ESR and the extra Noto font packs (~560MB)"
apt-get purge -y firefox-esr fonts-noto-cjk-extra fonts-noto-extra 2>/dev/null || true
apt-get autoremove -y

# ---------------------------------------------------------------- zram
step "Configuring zram swap (RAM-compressed swap, spares the eMMC)"
cat > /etc/default/zramswap <<'ZR'
ALGO=lz4
PERCENT=100
PRIORITY=100
ZR
systemctl enable zramswap.service
systemctl restart zramswap.service

# ---------------------------------------------------------------- journald
step "Capping the systemd journal at 100MB"
mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nSystemMaxUse=100M\n' > /etc/systemd/journald.conf.d/size.conf
systemctl restart systemd-journald

# ---------------------------------------------------------------- updates
step "Enabling automatic security updates"
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'UU'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
UU
systemctl enable --now unattended-upgrades.service

# ---------------------------------------------------------------- firewall
step "Firewall: deny incoming, allow outgoing"
ufw default deny incoming
ufw default allow outgoing
ufw --force enable

# ---------------------------------------------------------------- NAS
if [[ $WANT_NAS -eq 1 ]]; then
  step "Adding NAS automounts (mounted on first access, unmounted when idle)"
  NAS_CONF="$(dirname "$(readlink -f "$0")")/nas.conf"
  [[ -f "$NAS_CONF" ]] || { echo "!! $NAS_CONF not found. Copy nas.conf.example to nas.conf and fill it in."; exit 1; }
  # shellcheck source=/dev/null
  source "$NAS_CONF"   # sets NAS and SHARES
  OPTS="credentials=/root/nas-credentials,uid=$TARGET_UID,gid=$TARGET_GID,iocharset=utf8,vers=3.0,_netdev,noauto,x-systemd.automount,x-systemd.idle-timeout=60,x-systemd.mount-timeout=10"
  while IFS='|' read -r share mnt; do
    [[ -z "$share" || "$share" == \#* ]] && continue
    mkdir -p "$mnt"
    if ! grep -qF "$NAS/$share " /etc/fstab; then
      echo "$NAS/$share $mnt cifs $OPTS 0 0" >> /etc/fstab
      echo "    added $mnt"
    fi
  done <<< "$SHARES"
  if [[ ! -f /root/nas-credentials ]]; then
    read -rp  "    NAS username: " NAS_USER
    read -rsp "    NAS password: " NAS_PASS; echo
    ( umask 077; printf 'username=%s\npassword=%s\n' "$NAS_USER" "$NAS_PASS" > /root/nas-credentials )
  fi
  systemctl daemon-reload
  systemctl restart remote-fs.target
fi

cat <<DONE

==> System setup done.
    Next, as $TARGET_USER (no sudo):   ~/dotfiles/install.sh
    Optional kids account:              sudo bash ~/kids_profile/setup_kids_profile.sh
    Then reboot.
DONE
