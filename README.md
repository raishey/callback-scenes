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

The repository also contains the **Commodore Classics** ambience pack
(`packs/commodore-classics/`): eight nostalgic backgrounds inspired by the
Commodore 64, VIC-20, PET and Amiga.

Starting with **0.3.1**, the single `callback-scenes` RPM bundles all 8
Commodore Classics ambiences (installed to `/usr/share/ambience/`), so only one
package needs to be installed. It provides and obsoletes the former separate
`ambience-commodore-classics` package, so upgrading over an existing pack
install is seamless.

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
packs/commodore-classics/
    generate_pack.py                 renders the 8 backgrounds, .ambience files, preview and spec
    ambience-commodore-classics.spec noarch RPM spec for the pack
    ambiences/<slug>/                <slug>.ambience + images/<slug>.jpg (2048x2048)
    preview-sheet.png                contact sheet of all 8 ambiences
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

The focused item always gets a 3 px `Theme.highlightColor` border.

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
# from the repository root; the spec expects the archive to unpack as callback-scenes-0.3.1/
git archive --format=tar.gz --prefix=callback-scenes-0.3.1/ -o ../callback-scenes-0.3.1.tar.gz HEAD
```

### Option A: Sailfish SDK (`sfdk`) on x86_64 Linux / Windows / Intel macOS

```bash
tar xf callback-scenes-0.3.1.tar.gz
cd callback-scenes-0.3.1
sfdk tools list                       # find your aarch64 build target name
sfdk config target=SailfishOS-<version>-aarch64
sfdk build
ls RPMS/                              # callback-scenes-0.3.1-1.aarch64.rpm
```

### Option B: Docker builder on an arm64 Linux host

```bash
tar xf callback-scenes-0.3.1.tar.gz
cd callback-scenes-0.3.1
mkdir -p ../rpmbuild
docker run --rm --platform linux/arm64 \
  -v "$PWD":/home/src:ro -v "$PWD/../rpmbuild":/home/rpmbuild \
  -w /home/src sailfishos-open/docker-sailfishos-builder:latest \
  bash -lc 'mkdir -p /home/rpmbuild/{SOURCES,SPECS} && \
            tar c --transform "s,^,callback-scenes-0.3.1/," --exclude RPMS . \
              | gzip > /home/rpmbuild/SOURCES/callback-scenes-0.3.1.tar.gz && \
            cp rpm/callback-scenes.spec /home/rpmbuild/SPECS/ && \
            mb2 -t SailfishOS-<version>-aarch64 build'
ls ../rpmbuild/RPMS/
```

The spec expects the tarball to unpack as `callback-scenes-0.3.1/`
(`%autosetup -n %{name}-%{version}`). A plain `.tar.gz` of the directory works
as well as `.tar.bz2`; adjust the file name if you repackage.

## Build the Commodore Classics pack (`rpmbuild`)

The pack is architecture independent (`BuildArch: noarch`). The spec copies
the ambiences from `%{_sourcedir}`, so point `_sourcedir` at the pack
directory and keep the RPM build tree outside the repository:

```bash
cd packs/commodore-classics
python3 generate_pack.py              # optional: regenerate images, metadata, preview and spec (needs Pillow)
PACK="$PWD"
TOP=$(mktemp -d)                      # temporary build tree outside the repo
rpmbuild -bb --define "_topdir $TOP" --define "_sourcedir $PACK" \
  "$PACK/ambience-commodore-classics.spec"
ls $TOP/RPMS/noarch/                  # ambience-commodore-classics-1.0.0-1.noarch.rpm
```

## Sideload over SSH

Enable Developer mode and Remote connection on the phone first.

```bash
scp RPMS/callback-scenes-0.3.1-1.aarch64.rpm defaultuser@<device-ip>:/tmp/
ssh defaultuser@<device-ip> "pkcon -y install-local /tmp/callback-scenes-0.3.1-1.aarch64.rpm"
# The 8 Commodore Classics ambiences are bundled in the callback-scenes RPM (0.3.1+).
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

- **Callback Scenes** source code (`src/`, `qml/`, packaging scripts) is licensed under the [MIT License](LICENSE).
- **Commodore Classics Ambience Pack** assets (`packs/commodore-classics/`) are licensed under CC-BY-SA-4.0.

*Commodore, C64, VIC-20, PET, Amiga, and Callback 8020 are trademarks of Commodore International Corporation. Sailfish OS is a trademark of Jolla. This is an independent community project.*
