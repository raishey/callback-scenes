#-------------------------------------------------
# callback-scenes (Callback Scenes) - native Sailfish OS (Silica) ambience
# coordinator & packager for the Commodore Callback 8020 (aarch64)
#-------------------------------------------------

TARGET = callback-scenes

CONFIG += sailfishapp c++11
QT += quick dbus gui

INCLUDEPATH += src

SOURCES += \
    src/main.cpp \
    src/ambiencemanager.cpp \
    src/ambiencepackager.cpp \
    src/schedulemanager.cpp

HEADERS += \
    src/ambiencemanager.h \
    src/ambiencepackager.h \
    src/schedulemanager.h

DISTFILES += \
    rpm/callback-scenes.spec \
    callback-scenes.desktop \
    qml/callback-scenes.qml \
    qml/pages/MainPage.qml \
    qml/pages/CreateAmbiencePage.qml \
    qml/pages/SchedulePage.qml \
    qml/cover/CoverPage.qml \
    README.md

# --- Installation layout -------------------------------------------------
# sailfishapp.prf already installs the binary to /usr/bin, the .desktop file
# to /usr/share/applications and (if present) qml/ and icons/<size>/ folders.
# The explicit rules below pin the exact destinations; installing the same
# file to the same path twice is harmless.

desktop.files = callback-scenes.desktop
desktop.path = /usr/share/applications
INSTALLS += desktop

qmlfiles.files = qml
qmlfiles.path = /usr/share/$${TARGET}
INSTALLS += qmlfiles

icon86.files = icons/86x86/$${TARGET}.png
icon86.path = /usr/share/icons/hicolor/86x86/apps
icon108.files = icons/108x108/$${TARGET}.png
icon108.path = /usr/share/icons/hicolor/108x108/apps
icon128.files = icons/128x128/$${TARGET}.png
icon128.path = /usr/share/icons/hicolor/128x128/apps
icon172.files = icons/172x172/$${TARGET}.png
icon172.path = /usr/share/icons/hicolor/172x172/apps
INSTALLS += icon86 icon108 icon128 icon172
