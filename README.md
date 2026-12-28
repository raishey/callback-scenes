# Callback Scenes

**Callback Scenes** is a native Qt5/QML (Sailfish Silica) ambience packager and
coordinator for the **Commodore Callback 8020** (customized Sailfish OS 5.3-era,
`aarch64`, 3.25" 480×640 display, physical T9/function keypad, touch off by
default).

It does two jobs:

1. **Create & package** new ambiences from pictures on the device: 2048×2048
   centre crop, palette extraction, `.ambience` metadata, a ready-to-build
   `noarch` RPM spec, and immediate on-device registration/activation.
2. **Coordinate** installed ambiences: list them, switch them over session
   D-Bus (`com.jolla.ambienced`), and schedule time-of-day switches with
   systemd user timers (including a Commodore Classics Day/Evening/Night preset).

Starting with **0.5.0**, Callback Scenes is the lightweight coordinator and
scheduler app only: the RPM no longer bundles any ambience images. Scenes are
installed separately as standalone `noarch` ambience pack RPMs, for example
from the **Ambiences** category in [CallRack](https://github.com/72ka/CallRack),
or created on the device with the app itself.

## Scene packs (installed separately)

| Pack | Scenes | Repository | Version |
|---|---|---|---|
| Commodore Classics Ambiences | 8 | [raishey/ambience-commodore-classics](https://github.com/raishey/ambience-commodore-classics) | 2.0.0-1 |
| Retro Computing Ambiences | 8 | [raishey/ambience-retro-computing](https://github.com/raishey/ambience-retro-computing) | 1.0.0-1 |
| Cray Supercomputers Ambiences | 5 | [raishey/ambience-cray-supercomputers](https://github.com/raishey/ambience-cray-supercomputers) | 1.0.0-1 |

| Pack | Scene | Slug | Highlight |
|---|---|---|---|
| Commodore Classics | C64 BASIC Blue | `c64-basic-blue` | `#7869C4` |
| Commodore Classics | C64 PETSCII Night | `c64-petscii-night` | `#70A4B2` |
| Commodore Classics | VIC-20 Cyan Classic | `vic20-cyan-classic` | `#0099A8` |
| Commodore Classics | PET Green Phosphor | `pet-green-phosphor` | `#33FF66` |
| Commodore Classics | PET White Phosphor | `pet-white-phosphor` | `#E8F4F0` |
| Commodore Classics | Amiga Workbench 1.3 | `amiga-workbench-13` | `#FF8800` |
| Commodore Classics | Amiga Copper Bars | `amiga-copper-bars` | `#FFB030` |
| Commodore Classics | Amiga Boing Grid | `amiga-boing-grid` | `#E03030` |
| Retro Computing | NeXTcube Slate | `nextcube-slate` | `#38C6D9` |
| Retro Computing | SGI Indigo IRIX | `sgi-indigo-irix` | `#00C8B8` |
| Retro Computing | ZX Spectrum 8-Bit | `zx-spectrum-8bit` | `#FF3B30` |
| Retro Computing | BeOS BeBox Midnight | `bebox-midnight` | `#FFCC00` |
| Retro Computing | Sun SPARCstation Violet | `sun-sparc-violet` | `#A86BFF` |
| Retro Computing | Atari Falcon Studio | `atari-falcon-studio` | `#00E5A0` |
| Retro Computing | PC-98 Midnight Vector | `pc98-midnight-vector` | `#FF3EB5` |
| Retro Computing | PDP-11 Front Panel | `pdp11-front-panel` | `#FF5A1F` |
| Cray Supercomputers | Cray-1 Red Bench | `cray1-red-bench` | `#E53935` |
| Cray Supercomputers | Cray-2 Fluorinert | `cray2-fluorinert` | `#00D4FF` |
| Cray Supercomputers | Cray X-MP Vector | `cray-xmp-vector` | `#FF6B00` |
| Cray Supercomputers | Cray Y-MP Obsidian | `cray-ymp-obsidian` | `#38B6FF` |
| Cray Supercomputers | Chippewa Vector Arc | `chippewa-vector-arc` | `#FFD166` |

Each pack installs its ambience bundles to `/usr/share/ambience/<slug>/` and a
hidden CallRack version marker (`/usr/share/applications/<pack>.desktop`,
`NoDisplay=true`) so CallRack can detect the installed version without adding a
home-screen icon. The packs are pure data with no extra dependencies.

**Upgrading from 0.4.x:** versions 0.3.1 through 0.4.4 bundled these 21 scenes
in the `callback-scenes` RPM. Upgrading to 0.5.0 removes those bundled files,
so install the scene packs afterwards to get the scenes back (schedule rules
refer to scenes by slug and keep working). Install the packs only after
updating to 0.5.0: the older app versions own the same `/usr/share/ambience/`
directories, so installing a pack alongside them fails with RPM file
conflicts. `ambience-commodore-classics` is versioned 2.0.0 so it is not
removed by the `Obsoletes: ambience-commodore-classics < 2.0.0` rule that
0.3.1 through 0.4.4 declared. 0.5.0 no longer provides or obsoletes
`ambience-commodore-classics`.

## Repository layout

```
callback-scenes.pro                  qmake project (CONFIG += sailfishapp, QT += quick dbus gui)
callback-scenes.desktop              launcher (Name=Callback Scenes) + [X-Sailjail] Sandboxing=Disabled (with rationale)
rpm/callback-scenes.spec             aarch64 RPM spec
src/main.cpp                         registers ambienceManager, ambiencePackager, scheduleManager
src/ambiencemanager.{h,cpp}          discovery, dconf active state, ambienced D-Bus switching
src/ambiencepackager.{h,cpp}         image scan, analysis, 2048x2048 export, .ambience + spec, register/apply
src/schedulemanager.{h,cpp}          schedules.json + systemd user timers
qml/callback-scenes.qml              ApplicationWindow (portrait), MainPage + CoverPage
qml/pages/MainPage.qml               keypad-first ambience list + softkey bar
qml/pages/CreateAmbiencePage.qml     image picker, 3:4 preview, palette, create/export
qml/pages/SchedulePage.qml           schedule rules, Commodore preset, Sync Timers
qml/cover/CoverPage.qml              active ambience + Next cover action
icons/<size>/callback-scenes.png     86, 108, 128, 172 px
```

## Keypad controls (touch still works as a fallback)

| Page | Key | Action |
|---|---|---|
| Main | Up / Down | move focus |
| Main | OK / Enter / Select | apply focused ambience |
| Main | 1 – 9 | apply the ambience in that row |
| Main | C or * | open Create Ambience |
| Main | S or # | open Schedule |
| Main | R or 0 | refresh list and active state |
| Create | Up / Down | pick picture / move between controls |
| Create | OK | select picture / toggle / edit name / run button |
| Create | Left / Right | toggle `lightondark` / `darkonlight` on the scheme control |
| Create | * | Create & Apply Now |
| Create | # | Export RPM Bundle |
| Schedule | Up / Down | move between rules and buttons |
| Schedule | OK | toggle enable/disable (or press focused button) |
| Schedule | * or P | load Commodore Classics Day/Night preset |
| Schedule | # or T | Sync Timers |
| Schedule | Delete | remove focused rule |

The focused item always gets a clear highlight: a 3 px `Theme.highlightColor` border on the
control pages, and on the Main scene list a translucent wash in the scene's own
`highlightColor` plus a bright frame.

Since **0.6.0**, the Main scene list shows double-height (131 px), full-width wallpaper
preview rows like the native Sailfish Ambiences page (four rows visible on 480×640). Each
row shows the scene wallpaper under a dark scrim, with the scene number and name at the
lower-left in the scene's `highlightColor` and the active ✓ / user-created + marker on the
right. Numbering and all keypad controls are unchanged.

## Data locations on the device

| What | Path |
|---|---|
| Installed ambiences (read) | `/usr/share/ambience/*/*.ambience` |
| User ambiences discovered by the app | `~/.local/share/callback-scenes/ambiences/*/*.ambience` |
| Exported bundles + RPM spec | `~/.local/share/callback-scenes/exports/<slug>/` |
| Schedules | `~/.config/callback-scenes/schedules.json` |
| Generated timers | `~/.config/systemd/user/callback-scenes-<id>.{service,timer}` |

## Build the app (aarch64)

The app contains C++ so it must be built for `aarch64` with the Sailfish SDK
or the Sailfish build container. (Do not deploy `armv7hl` builds.)

### Source archive

```bash
# from the repository root; the spec expects the archive to unpack as callback-scenes-0.6.0/
git archive --format=tar.gz --prefix=callback-scenes-0.6.0/ -o ../callback-scenes-0.6.0.tar.gz HEAD
```

### Option A: Sailfish SDK (`sfdk`) on x86_64 Linux / Windows / Intel macOS

```bash
tar xf callback-scenes-0.6.0.tar.gz
cd callback-scenes-0.6.0
sfdk tools list                       # find your aarch64 build target name
sfdk config target=SailfishOS-<version>-aarch64
sfdk build
ls RPMS/                              # callback-scenes-0.6.0-1.aarch64.rpm
```

### Option B: Docker builder on an arm64 Linux host

```bash
tar xf callback-scenes-0.6.0.tar.gz
cd callback-scenes-0.6.0
mkdir -p ../rpmbuild
docker run --rm --platform linux/arm64 \
  -v "$PWD":/home/src:ro -v "$PWD/../rpmbuild":/home/rpmbuild \
  -w /home/src sailfishos-open/docker-sailfishos-builder:latest \
  bash -lc 'mkdir -p /home/rpmbuild/{SOURCES,SPECS} && \
            tar c --transform "s,^,callback-scenes-0.6.0/," --exclude RPMS . \
              | gzip > /home/rpmbuild/SOURCES/callback-scenes-0.6.0.tar.gz && \
            cp rpm/callback-scenes.spec /home/rpmbuild/SPECS/ && \
            mb2 -t SailfishOS-<version>-aarch64 build'
ls ../rpmbuild/RPMS/
```

The spec expects the tarball to unpack as `callback-scenes-0.6.0/`
(`%autosetup -n %{name}-%{version}`). A plain `.tar.gz` of the directory works
as well as `.tar.bz2`; adjust the file name if you repackage.

## Scene pack RPMs (`noarch`)

The scene packs are built and released from their own repositories (see
[Scene packs](#scene-packs-installed-separately)). Each pack repository has a
`rpm/<pack>.spec` with `BuildArch: noarch`, for example:

```bash
git clone https://github.com/raishey/ambience-commodore-classics
cd ambience-commodore-classics
TOP=$(mktemp -d)
rpmbuild -bb --define "_topdir $TOP" --buildroot "$TOP/BUILDROOT" --build-in-place \
  rpm/ambience-commodore-classics.spec
ls $TOP/RPMS/noarch/                  # ambience-commodore-classics-2.0.0-1.noarch.rpm
```

## Sideload over SSH

Enable Developer mode and Remote connection on the phone first.

```bash
scp RPMS/callback-scenes-0.6.0-1.aarch64.rpm defaultuser@<device-ip>:/tmp/
ssh defaultuser@<device-ip> "pkcon -y install-local /tmp/callback-scenes-0.6.0-1.aarch64.rpm"
# 0.5.0 ships no scenes. Install scene packs from CallRack's Ambiences category, or manually, e.g.:
scp ambience-commodore-classics-2.0.0-1.noarch.rpm defaultuser@<device-ip>:/tmp/
ssh defaultuser@<device-ip> "pkcon -y install-local /tmp/ambience-commodore-classics-2.0.0-1.noarch.rpm"
```

If PackageKit refuses a local install as `defaultuser`, run it with `devel-su`
interactively on the device.

## On-device verification

```bash
# D-Bus interface of ambienced (confirm setAmbience / createAmbience signatures)
busctl --user call com.jolla.ambienced /com/jolla/ambienced org.freedesktop.DBus.Introspectable introspect

# Switch manually from the shell
dbus-send --session --print-reply --dest=com.jolla.ambienced /com/jolla/ambienced \
  com.jolla.ambienced.setAmbience string:"file:///usr/share/ambience/c64-basic-blue/c64-basic-blue.ambience"

# Active ambience
dconf read /desktop/jolla/theme/active_ambience
dconf dump /desktop/jolla/theme/

# Installed pack contents
ls -R /usr/share/ambience/ | grep -E 'c64|vic20|pet-|amiga'

# Launch Callback Scenes from a shell to see qWarning output
/usr/bin/callback-scenes

# Created bundles
ls -R ~/.local/share/callback-scenes/

# Schedules and timers
cat ~/.config/callback-scenes/schedules.json
systemctl --user list-timers --all 'callback-scenes-*'
systemctl --user status 'callback-scenes-commodore-day.timer'
journalctl --user -u 'callback-scenes-*' -n 50 --no-pager
journalctl --user -u ambienced -n 50 --no-pager
```

## Behaviour notes

- **Sailjail is disabled** (`Sandboxing=Disabled`) because the app calls
  `com.jolla.ambienced`, reads `/usr/share/ambience/`, and writes and controls
  systemd user timers. See the comment in the `.desktop` file.
- **Created ambiences:** `ambienced` loads installed bundles from
  `/usr/share/ambience/` (installed by RPM). For instant on-device use,
  *Create & Apply Now* registers the processed 2048×2048 JPEG with
  `createAmbience` and activates it with `setAmbience`; ambienced derives its
  own colours for image-created ambiences. The full colour metadata is kept in
  the exported `.ambience`, which is installed by building the generated
  `noarch` spec:
  `rpmbuild -bb --define "_sourcedir $PWD" ambience-<slug>.spec` (run inside the export directory).
- **Timers** are idempotent: each service compares
  `dconf read /desktop/jolla/theme/active_ambience` with its target and skips
  the D-Bus call if it is already active. Sync rewrites units, removes units for
  deleted rules, runs `systemctl --user daemon-reload`, and enables or disables
  each timer to match its rule.
- Ringer and notification tones are never written into generated `.ambience` files.
- `dconf read` output is parsed defensively; if `dconf` is missing the active
  ambience shows as "Unknown".

## Copyright & License

Copyright © 2026 Steve Hebert.

- All **Callback Scenes** source code (`src/`, `qml/`, packaging scripts) is licensed under the [MIT License](LICENSE). The **Commodore Classics**, **Retro Computing** and **Cray Supercomputers** ambience artwork now lives in the separate scene pack repositories listed above and is also MIT licensed.

*Commodore, C64, VIC-20, PET, Amiga, and Callback 8020 are trademarks of Commodore International Corporation. Sailfish OS is a trademark of Jolla. This is an independent community project.*
