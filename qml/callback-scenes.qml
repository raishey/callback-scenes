// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

import QtQuick 2.6
import Sailfish.Silica 1.0
import "pages"

ApplicationWindow {
    id: appWindow

    // Commodore Callback 8020 internal display is 480x640 portrait.
    allowedOrientations: Orientation.Portrait

    initialPage: Qt.resolvedUrl("pages/MainPage.qml")
    cover: Qt.resolvedUrl("cover/CoverPage.qml")

    onApplicationActiveChanged: {
        if (applicationActive) {
            ambienceManager.refreshActive()
        }
    }
}
