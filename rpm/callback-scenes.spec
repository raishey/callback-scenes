Name:       callback-scenes
Summary:    Callback Scenes - keypad-first ambience packager and coordinator for the Commodore Callback 8020
Version:    0.6.0
Release:    1
License:    MIT
Source0:    %{name}-%{version}.tar.bz2

BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Gui)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5DBus)
BuildRequires:  desktop-file-utils

Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   libsailfishapp
Requires:   dconf
Requires:   dbus
Requires:   systemd

%description
Native Sailfish OS (Silica) app for the Commodore Callback 8020. Discovers
installed ambiences and switches them over session D-Bus
(com.jolla.ambienced), creates new ambiences from pictures on the device
(2048x2048 crop, extracted palette, .ambience metadata and a ready-to-build
noarch RPM spec), and schedules time-of-day ambience switches with systemd
user timers. The UI is designed for the 480x640 display with touch disabled
and is fully operable from the physical keypad.

%prep
%autosetup -n %{name}-%{version}

%build
%qmake5
%make_build

%install
%qmake5_install
desktop-file-validate %{buildroot}%{_datadir}/applications/%{name}.desktop

%post
systemctl-user restart ambienced.service || :

%postun
systemctl-user restart ambienced.service || :

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png

%changelog
* Mon Dec 28 2026 Steve Hebert <steve.hebert@gmail.com> - 0.6.0-1
- Main scene list now uses double-height (131 px), full-width wallpaper preview rows modelled on the
  native Sailfish Ambiences page: four rows fit between the header and the softkey bar.
- Wallpaper previews load asynchronously with sourceSize.width 480 and PreserveAspectCrop, over a
  bottom-weighted dark scrim; the keypad-focused row gets a translucent wash in the scene's own
  highlight colour plus a bright frame.
- Scene names sit lower-left in the scene's highlightColor (white when focused) with the existing
  1-9 numbering kept; the active (checkmark) / user-created (+) marker stays on the right.
- ambienceManager adds wallpaperPreviewUrl, set only when the wallpaper file exists (wallpaperAvailable),
  so missing wallpapers fall back to a tinted backdrop instead of a broken image.
- Keypad navigation, 1-9 quick apply, *, #, 0 and scene numbering are unchanged; no paging.
- Add X-CallRack-Version=0.6.0 for CallRack update detection.

* Fri Dec 25 2026 Steve Hebert <steve.hebert@gmail.com> - 0.5.0-1
- Stop bundling ambience scenes: remove the packs/ sources and the /usr/share/ambience/* payload.
  Callback Scenes is now the lightweight coordinator/scheduler app; scene packs are installed
  separately (CallRack Ambiences category), starting with ambience-commodore-classics 2.0.0,
  ambience-retro-computing 1.0.0 and ambience-cray-supercomputers 1.0.0.
- Drop Provides/Obsoletes: ambience-commodore-classics so the standalone pack can be installed.
- Upgrading from 0.4.4 removes the 21 bundled scenes; reinstall them from the separate packs.
- Empty scene list hints at installing packs from CallRack's Ambiences category or creating one with *.
- Add X-CallRack-Version=0.5.0 for CallRack update detection.

* Thu Dec 24 2026 Steve Hebert <steve.hebert@gmail.com> - 0.4.4-1
- Fix app launch from the Sailfish launcher icon in 0.4.2/0.4.3: link with -rdynamic so main is exported in the dynamic symbol table for booster-silica-qt5 (invoker), and restore the /usr/share/callback-scenes/lib RUNPATH to match sailfishapp.prf.
- Add X-CallRack-Version=0.4.4 for CallRack update detection.

* Thu Dec 24 2026 Steve Hebert <steve.hebert@gmail.com> - 0.4.3-1
- Fix app launch hang in 0.4.2: defer the startup systemd timer sync until after the window is shown.
- Skip systemctl entirely at startup when the generated unit files are already current and 0644.
- Add X-CallRack-Version=0.4.3 for CallRack update detection.

* Thu Dec 24 2026 Steve Hebert <steve.hebert@gmail.com> - 0.4.2-1
- Sort schedule rules chronologically by time of day (00:00 to 23:59) and preserve cursor focus on the edited or newly added rule.
- Auto-sync systemd user timer units on app startup so upgrades refresh unit files automatically.
- Write generated systemd unit files with 0644 permissions to eliminate systemd world-writable warnings.
- Add X-CallRack-Version=0.4.2 for CallRack update detection.

* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.4.1-1
- Bundle 5 new Cray Supercomputers ambiences: Cray-1 Red Bench, Cray-2 Fluorinert, Cray X-MP Vector,
  Cray Y-MP Obsidian, Chippewa Vector Arc (21 bundled ambiences in total).
- Add X-CallRack-Version=0.4.1 for CallRack update detection.

* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.4.0-1
- Bundle 8 new Retro Computing ambiences: NeXTcube Slate, SGI Indigo IRIX, ZX Spectrum 8-Bit,
  BeOS BeBox Midnight, Sun SPARCstation Violet, Atari Falcon Studio, PC-98 Midnight Vector,
  PDP-11 Front Panel (16 bundled ambiences in total).
- Add X-CallRack-Version=0.4.0 for CallRack update detection.

* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.3.3-1
- Fix scheduled timer switch: pass --type=method_call --print-reply to dbus-send so com.jolla.ambienced.setAmbience is actually invoked.

* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.3.2-1
- Unify all source code and bundled Commodore Classics ambience artwork under the MIT License.

* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.3.1-1
- Bundle the 8 Commodore Classics ambiences in the callback-scenes RPM (all-in-one package).
- Provide/obsolete ambience-commodore-classics so upgrading over the separate pack is seamless.
- Add X-CallRack-Version=0.3.1 for CallRack update detection.

* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.3.0-1
- Add keypad-first EditRulePage to add and edit schedule rules (time, scene, status, label).
- Update SchedulePage so OK edits, Left/Right toggles ON/OFF, * adds a rule, and # loads the Commodore preset.

* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.2.0-1
- Fix Sailfish Silica 1.0 compatibility (onApplicationActiveChanged, TruncationMode.Elide, ListItem.contentHeight, libsailfishapp Requires).
- Polish Main, New Scene, and Schedule pages for 480x640 T9 keypad use.

* Wed Dec 23 2026 Commodore Callback 8020 ambience project <dev@example.com> - 0.1.0-1
- Initial scaffold: keypad-first UI, D-Bus ambience switching, on-device
  ambience packager/export, systemd user timer scheduler with Commodore preset.
