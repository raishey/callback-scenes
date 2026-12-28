// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

import QtQuick 2.6
import Sailfish.Silica 1.0

// Main page: list of installed scenes (ambiences), designed for 480x640 T9 keypad.
//   Up/Down        move focus
//   OK/Enter       apply focused scene
//   1-9            apply scene in that row instantly
//   * (or C)       open New Scene page
//   # (or S)       open Schedule page
//   0 (or R)       refresh list + active state
Page {
    id: mainPage

    // Double-height, full-width wallpaper preview rows (native Ambiences style):
    // 640 - 76 header - 40 softkey bar = 524 px => exactly 4 rows of 131 px.
    readonly property int rowHeight: 131

    function applyRow(index) {
        if (index < 0 || index >= ambienceManager.count) return
        var r = ambienceManager.applyIndex(index)
        statusBanner.text = r.ok ? qsTr("Applied %1").arg(ambienceManager.ambienceAt(index).displayName)
                                 : qsTr("Failed: %1").arg(r.error)
        statusTimer.restart()
    }

    function openCreate() {
        pageStack.push(Qt.resolvedUrl("CreateAmbiencePage.qml"))
    }

    function openSchedule() {
        pageStack.push(Qt.resolvedUrl("SchedulePage.qml"))
    }

    function refreshAll() {
        ambienceManager.refresh()
        statusBanner.text = qsTr("Refreshed (%1 scenes)").arg(ambienceManager.count)
        statusTimer.restart()
    }

    Timer {
        id: statusTimer
        interval: 3000
        onTriggered: statusBanner.text = ""
    }

    onStatusChanged: {
        if (status === PageStatus.Active) {
            ambienceManager.refreshActive()
            ambienceList.forceActiveFocus()
        }
    }

    // Two-line compact header with zero overlap on 480x640.
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 76

        // Line 1: App title (left) + count (right)
        Label {
            id: titleLabel
            anchors { left: parent.left; leftMargin: 14; top: parent.top; topMargin: 6 }
            text: qsTr("Callback Scenes")
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.highlightColor
        }
        Label {
            anchors { right: parent.right; rightMargin: 14; baseline: titleLabel.baseline }
            text: qsTr("%1 scenes").arg(ambienceManager.count)
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.secondaryColor
        }

        // Line 2: Active scene swatch + name (or transient status message)
        Rectangle {
            id: activeSwatch
            width: 16; height: 16; radius: 3
            anchors { left: parent.left; leftMargin: 14; bottom: parent.bottom; bottomMargin: 10 }
            color: ambienceManager.activeHighlightColor
            border.color: Theme.primaryColor
            border.width: 1
            visible: statusBanner.text.length === 0
        }
        Label {
            id: activeLabel
            anchors {
                left: activeSwatch.right; leftMargin: 8
                right: parent.right; rightMargin: 14
                verticalCenter: activeSwatch.verticalCenter
            }
            visible: statusBanner.text.length === 0
            truncationMode: TruncationMode.Elide
            text: qsTr("Active: %1").arg(ambienceManager.activeAmbienceName)
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.primaryColor
        }
        Label {
            id: statusBanner
            anchors {
                left: parent.left; leftMargin: 14
                right: parent.right; rightMargin: 14
                verticalCenter: activeSwatch.verticalCenter
            }
            visible: text.length > 0
            truncationMode: TruncationMode.Elide
            text: ambienceManager.lastError
            font.pixelSize: Theme.fontSizeExtraSmall
            color: ambienceManager.lastError.length > 0 ? Theme.errorColor : Theme.highlightColor
        }

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: Theme.secondaryHighlightColor
        }
    }

    SilicaListView {
        id: ambienceList
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: softkeyBar.top }
        model: ambienceManager.ambiences
        focus: mainPage.status === PageStatus.Active
        clip: true
        currentIndex: Math.max(0, ambienceManager.activeIndex)
        highlightMoveDuration: 100
        preferredHighlightBegin: rowHeight
        preferredHighlightEnd: height - rowHeight

        Keys.onPressed: {
            var k = event.key
            if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
                mainPage.applyRow(currentIndex); event.accepted = true
            } else if (k >= Qt.Key_1 && k <= Qt.Key_9) {
                mainPage.applyRow(k - Qt.Key_1); event.accepted = true
            } else if (k === Qt.Key_Asterisk || k === Qt.Key_C) {
                mainPage.openCreate(); event.accepted = true
            } else if (k === Qt.Key_NumberSign || k === Qt.Key_S) {
                mainPage.openSchedule(); event.accepted = true
            } else if (k === Qt.Key_0 || k === Qt.Key_R) {
                mainPage.refreshAll(); event.accepted = true
            }
        }

        delegate: ListItem {
            id: row
            width: ambienceList.width
            height: mainPage.rowHeight
            contentHeight: mainPage.rowHeight
            clip: true
            readonly property bool focused: ListView.isCurrentItem && ambienceList.activeFocus
            readonly property bool isActive: modelData.ambienceUrl === ambienceManager.activeAmbience
                                             || modelData.wallpaperUrl === ambienceManager.activeAmbience
            // Scene's own highlight colour; fall back to the theme accent if it is missing/invalid.
            readonly property color sceneColor: {
                var h = modelData.highlightColor
                return (h && h.length > 0) ? h : Theme.highlightColor
            }
            // ambienceManager only sets wallpaperPreviewUrl when the file exists.
            readonly property string previewUrl: modelData.wallpaperPreviewUrl ? modelData.wallpaperPreviewUrl : ""

            onClicked: {
                ambienceList.currentIndex = index
                mainPage.applyRow(index)
            }

            // Fallback backdrop (also the visible background when a wallpaper is missing).
            Rectangle {
                anchors.fill: parent
                color: row.sceneColor
            }
            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: 0.55
            }

            // Full-bleed wallpaper preview, decoded small for fast scrolling on the 8020.
            Image {
                id: preview
                anchors.fill: parent
                source: row.previewUrl
                fillMode: Image.PreserveAspectCrop
                horizontalAlignment: Image.AlignHCenter
                verticalAlignment: Image.AlignVCenter
                asynchronous: true
                cache: true
                sourceSize.width: 480
                visible: status === Image.Ready
            }

            // Subtle scrim, darker toward the bottom where the name sits, so text
            // stays readable on bright wallpapers.
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#26000000" }
                    GradientStop { position: 0.45; color: "#40000000" }
                    GradientStop { position: 1.0; color: "#C8000000" }
                }
            }

            // Keypad focus: translucent wash in the scene's highlight colour
            // (like the highlighted row on the native Ambiences page).
            Rectangle {
                anchors.fill: parent
                visible: row.focused
                color: row.sceneColor
                opacity: 0.58
            }
            // Bright frame so the focused row is unmistakable even on a
            // wallpaper that shares the scene's highlight colour.
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                visible: row.focused
                border.width: 3
                border.color: "#ffffff"
                opacity: 0.9
            }

            // Hairline separator between rows.
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: "#66000000"
            }

            // Existing scene numbering (1-9 quick keys), lower-left before the name.
            Label {
                id: numberBadge
                anchors { left: parent.left; leftMargin: 14; baseline: nameLabel.baseline }
                text: index < 9 ? (index + 1) : ""
                font.pixelSize: Theme.fontSizeSmall
                font.bold: true
                color: "#ffffff"
                opacity: 0.85
                style: Text.Outline
                styleColor: "#cc000000"
            }

            Label {
                id: nameLabel
                anchors {
                    left: parent.left; leftMargin: index < 9 ? 40 : 14
                    right: statusMark.left; rightMargin: 10
                    bottom: parent.bottom; bottomMargin: 10
                }
                text: modelData.displayName
                font.pixelSize: Theme.fontSizeMedium
                font.bold: row.focused
                color: row.focused ? "#ffffff" : row.sceneColor
                truncationMode: TruncationMode.Elide
                style: Text.Outline
                styleColor: "#cc000000"
            }

            // Right-side status: ✓ active scene, + user-created scene.
            Label {
                id: statusMark
                anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                text: row.isActive ? "✓" : (modelData.source === "user" ? "+" : "")
                color: "#ffffff"
                font.pixelSize: Theme.fontSizeLarge
                style: Text.Outline
                styleColor: "#cc000000"
            }
        }

        ViewPlaceholder {
            enabled: ambienceManager.count === 0
            text: qsTr("No scenes found")
            hintText: qsTr("Install a scene pack from CallRack's Ambiences category, or press * to create one from a picture")
        }
    }

    // Bottom keypad action bar matching the physical T9 * and # keys.
    Rectangle {
        id: softkeyBar
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 40
        color: Theme.rgba(Theme.overlayBackgroundColor, 0.92)

        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 1
            color: Theme.secondaryHighlightColor
        }

        MouseArea {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: parent.width / 2
            onClicked: mainPage.openCreate()
            Row {
                anchors.centerIn: parent
                spacing: 6
                Label { text: "*"; font.pixelSize: Theme.fontSizeSmall; color: Theme.highlightColor }
                Label { text: qsTr("New Scene"); font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.primaryColor }
            }
        }

        Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; bottom: parent.bottom; topMargin: 8; bottomMargin: 8 }
            width: 1
            color: Theme.secondaryColor
            opacity: 0.4
        }

        MouseArea {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: parent.width / 2
            onClicked: mainPage.openSchedule()
            Row {
                anchors.centerIn: parent
                spacing: 6
                Label { text: "#"; font.pixelSize: Theme.fontSizeSmall; color: Theme.highlightColor }
                Label { text: qsTr("Schedule"); font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.primaryColor }
            }
        }
    }
}
