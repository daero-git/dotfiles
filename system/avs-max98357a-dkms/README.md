---
tags:
  - claude-generated
---

# Speaker fix for Coral/Babymega Chromebooks on Debian

On these Chromebooks the built-in speakers go through a MAX98357A amplifier.
Debian 13's kernel detects the amp, but it doesn't ship the Intel AVS board
driver (`snd-soc-avs-max98357a`) that connects the amp to the sound system.
So the only output is a dummy one and the speakers stay silent. The headset
jack and the microphones work without this fix.

This folder builds that driver from the upstream kernel source
(`sound/soc/intel/avs/boards/max98357a.c` plus `../utils.h`, from the 6.12
stable tree) as a DKMS module. DKMS rebuilds it automatically when a new
kernel is installed.

## Install

```
sudo sh ~/dotfiles/system/avs-max98357a-dkms/install.sh
pulseaudio -k   # restart the sound server, or log out and back in
```

`/proc/asound/cards` should then list an `avs_max98357a` card. Pick the
speakers from the panel's volume control.

## If the sound stops after a kernel update

Run `dkms status` to check whether the module was rebuilt. If Debian moves to
a kernel series other than 6.12, download `max98357a.c` and `utils.h` again
from that version's source tree into `src/`, and run `install.sh` again.
