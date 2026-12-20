#!/bin/sh
# Installs the Intel AVS max98357a speaker board driver (missing from Debian's kernel) via DKMS.
set -e
apt-get install -y dkms linux-headers-amd64 "linux-headers-$(uname -r)"
rm -rf /usr/src/snd-soc-avs-max98357a-6.12
cp -r "$(dirname "$0")/src" /usr/src/snd-soc-avs-max98357a-6.12
dkms remove snd-soc-avs-max98357a/6.12 --all 2>/dev/null || true
dkms install snd-soc-avs-max98357a/6.12
modprobe snd-soc-avs-max98357a
echo "Done. Speakers card:"; cat /proc/asound/cards
