Name:       ambience-commodore-classics
Version:    1.0.0
Release:    1
Summary:    Commodore Classics ambience pack for Sailfish OS (Callback 8020)
License:    CC-BY-SA-4.0
BuildArch:  noarch

%description
Eight nostalgic Sailfish OS ambiences inspired by classic Commodore
computers: C64 BASIC Blue, C64 PETSCII Night, VIC-20 Cyan Classic,
PET Green Phosphor, PET White Phosphor, Amiga Workbench 1.3,
Amiga Copper Bars and Amiga Boing Grid. Backgrounds are 2048x2048 and
composed for the Commodore Callback 8020's 480x640 portrait display.

%install
install -d %{buildroot}/usr/share/ambience
cp -a %{_sourcedir}/ambiences/* %{buildroot}/usr/share/ambience/
find %{buildroot}/usr/share/ambience -type d -exec chmod 755 {} +
find %{buildroot}/usr/share/ambience -type f -exec chmod 644 {} +

%post
systemctl-user restart ambienced.service || :

%postun
systemctl-user restart ambienced.service || :

%files
%defattr(-,root,root,-)
/usr/share/ambience/*
