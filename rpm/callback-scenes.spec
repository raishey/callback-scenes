Name:       callback-scenes
Summary:    Callback Scenes - keypad-first ambience packager and coordinator for the Commodore Callback 8020
Version:    0.3.0
Release:    4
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

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png

%changelog
* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.3.0-1
- Add keypad-first EditRulePage to add and edit schedule rules (time, scene, status, label).
- Update SchedulePage so OK edits, Left/Right toggles ON/OFF, * adds a rule, and # loads the Commodore preset.

* Wed Dec 23 2026 Steve Hebert <steve.hebert@gmail.com> - 0.2.0-1
- Fix Sailfish Silica 1.0 compatibility (onApplicationActiveChanged, TruncationMode.Elide, ListItem.contentHeight, libsailfishapp Requires).
- Polish Main, New Scene, and Schedule pages for 480x640 T9 keypad use.

* Wed Dec 23 2026 Commodore Callback 8020 ambience project <dev@example.com> - 0.1.0-1
- Initial scaffold: keypad-first UI, D-Bus ambience switching, on-device
  ambience packager/export, systemd user timer scheduler with Commodore preset.
