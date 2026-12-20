---
tags:
  - claude-generated
---

# Setting up another Chromebook like Daero

For a second **Coral/Babymega Chromebook** (Celeron N3350, 4GB, 32GB eMMC).
Daero runs **MrChromebox UEFI firmware (Full ROM)** and **Debian 13 (trixie) + XFCE**.
These are the steps in order.

## 1. Firmware: replace ChromeOS's with UEFI (one-time, manual)

1. Turn on Developer Mode. Press Esc + Refresh + Power, then Ctrl+D at the recovery screen. **This wipes the Chromebook.**
2. Turn off firmware write-protect. Look up the method for "Coral" on
   MrChromebox's *Supported Devices* page (docs.mrchromebox.tech) and follow it exactly.
3. From ChromeOS's shell (Ctrl+Alt+T, type `shell`), run MrChromebox's firmware utility script
   and pick **UEFI Full ROM**. **Save the firmware backup it offers to a USB stick.**
4. Reboot. You should now see a coreboot/UEFI boot screen instead of ChromeOS.

Daero reports `MrChromebox-2512.2` (`cat /sys/class/dmi/id/bios_version`). Any newer release is fine.

## 2. Install Debian 13

- Use the standard Debian 13 amd64 netinst on a USB stick. Choose the **Xfce** desktop and the **laptop** task.
- Use the same username as on Daero (`nick`). The kids-profile script has `/home/nick` written into it.
- Locale is en_CA, keyboard **gb** (that's what Daero uses), and timezone America/Toronto or New_York.
- Take the guided whole-disk partitioning. The swap partition it makes stays as a fallback behind zram.

## 3. Bring the setup files over

Copy **`~/dotfiles`** (including the private `system/nas.conf`, which isn't on GitHub, so bring it by USB stick if you clone the repo) and, if this machine gets a kids account, **`~/kids_profile`** from Daero
into the new machine's home folder. You can use a USB stick (run `umount` before you pull it out) or a private GitHub
repo (`gh repo create dotfiles --private --source ~/dotfiles --push` on Daero, then `git clone` on the new one).

## 4. Run the system script (needs sudo)

```
sudo bash ~/dotfiles/system/setup-system.sh --hostname NEWNAME --nas
```

What it does: sets the hostname; installs Intel/SOF firmware, microcode, the XFCE extras, themes and Brave; removes Firefox
and the ~560MB of CJK/extra Noto fonts; turns on **zram** swap; caps the **journal at 100MB**;
turns on **unattended security upgrades**; builds the missing **speaker driver**; sets **ufw** to deny incoming. `--nas` adds the
NAS automounts listed in `system/nas.conf` under `/mnt/nas/` and asks for the NAS login, which it saves root-only in
`/root/nas-credentials`. The password is **not** copied from Daero. Add `--extras` for nodejs/npm/stockfish/gh.

## 5. Run the desktop script (no sudo)

```
~/dotfiles/install.sh
```

This sets up the Conky clock and moon widgets, the tinted Variety wallpaper, and the XFCE panel and keyboard shortcuts.
The hardware is identical, so `wlp1s0` and `BAT0` should match. Check with `ip -br link` and `ls /sys/class/power_supply` anyway.

## 6. Optional: kids account

```
sudo bash ~/kids_profile/setup_kids_profile.sh
```

## 7. Things the scripts don't do

- **Apps installed from downloaded .deb files**: Proton Mail and Proton Pass (from proton.me) and Obsidian.
- **Brave sign-in and sync**, **`gh auth login`**, and git `user.name`/`user.email`.
- **Personal data**: anything in `~/Documents`, `~/projects`, etc.
- Reboot once at the end. Check that audio works: `/proc/asound/cards` should list `avs_max98357a` (the speakers, built by `setup-system.sh` from `system/avs-max98357a-dkms/`) and `avs_da7219` (the headset jack). Also check that `swapon --show` lists `/dev/zram0`.
