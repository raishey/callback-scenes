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

    readonly property int rowHeight: 56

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
            contentHeight: mainPage.rowHeight
            readonly property bool focused: ListView.isCurrentItem && ambienceList.activeFocus
            readonly property bool isActive: modelData.ambienceUrl === ambienceManager.activeAmbience
                                             || modelData.wallpaperUrl === ambienceManager.activeAmbience

            onClicked: {
                ambienceList.currentIndex = index
                mainPage.applyRow(index)
            }

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                anchors.topMargin: 3
                anchors.bottomMargin: 3
                radius: 6
                color: row.isActive ? Theme.rgba(Theme.highlightColor, 0.16) : "transparent"
                border.width: row.focused ? 3 : 0
                border.color: Theme.highlightColor
            }

            Label {
                id: numberBadge
                anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                width: 22
                text: index < 9 ? (index + 1) : ""
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
            }

            Rectangle {
                id: swatch
                width: 32; height: 32; radius: 6
                anchors { left: numberBadge.right; leftMargin: 4; verticalCenter: parent.verticalCenter }
                color: modelData.highlightColor
                border.width: 2
                border.color: modelData.colorScheme === "darkonlight" ? "#ffffff" : "#000000"
            }

            Label {
                anchors {
                    left: swatch.right; leftMargin: 12
                    right: activeMark.left; rightMargin: 8
                    verticalCenter: parent.verticalCenter
                }
                text: modelData.displayName
                font.pixelSize: Theme.fontSizeSmall
                color: row.focused ? Theme.highlightColor : Theme.primaryColor
                truncationMode: TruncationMode.Elide
            }

            Label {
                id: activeMark
                anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                text: row.isActive ? "✓" : (modelData.source === "user" ? "+" : "")
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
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
