import QtQuick 2.6
import Sailfish.Silica 1.0

// Schedule page: manage automatic time-of-day scene switches.
//   Up/Down           move between rules
//   OK/Enter          toggle focused rule ON/OFF (and sync timers)
//   * (or P)          load the Commodore Classics Day/Night preset
//   # (or T)          sync systemd timers
//   0 / Delete        remove the focused rule
Page {
    id: schedulePage

    property int cursor: 0
    property string toastText: ""
    readonly property int ruleCount: scheduleManager.schedules.length

    function clampCursor() {
        if (ruleCount === 0) { cursor = 0; return }
        if (cursor >= ruleCount) cursor = ruleCount - 1
        if (cursor < 0) cursor = 0
    }

    function showToast(msg) {
        toastText = msg
        toastTimer.restart()
    }

    function toggleAndSync(index) {
        if (index < 0 || index >= ruleCount) return
        scheduleManager.toggleEnabled(index)
        scheduleManager.syncSystemdTimers()
        showToast(scheduleManager.status)
    }

    function loadPresetAndSync() {
        scheduleManager.loadCommodorePreset()
        clampCursor()
        scheduleManager.syncSystemdTimers()
        showToast(qsTr("Loaded Commodore Day/Night preset"))
    }

    function syncNow() {
        scheduleManager.syncSystemdTimers()
        showToast(scheduleManager.status)
    }

    function removeFocused() {
        if (cursor < 0 || cursor >= ruleCount) return
        var label = scheduleManager.schedules[cursor].label
        scheduleManager.removeRule(scheduleManager.schedules[cursor].id)
        clampCursor()
        scheduleManager.syncSystemdTimers()
        showToast(qsTr("Removed %1").arg(label))
    }

    function timeOf(cal) {
        var parts = (cal || "").split(" ")
        if (parts.length < 2) return cal
        return parts[1].split(":").slice(0, 2).join(":")
    }

    function sceneName(url) {
        var i = ambienceManager.indexOfUrl(url)
        if (i >= 0) return ambienceManager.ambienceAt(i).displayName
        var s = (url || "").split("/")
        return s.length > 1 ? s[s.length - 2] : url
    }

    Timer {
        id: toastTimer
        interval: 3000
        onTriggered: toastText = ""
    }

    onStatusChanged: if (status === PageStatus.Active) keyCatcher.forceActiveFocus()
    Component.onCompleted: keyCatcher.forceActiveFocus()

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onPressed: {
            var k = event.key
            if (k === Qt.Key_Down) {
                if (schedulePage.ruleCount > 0)
                    schedulePage.cursor = Math.min(schedulePage.cursor + 1, schedulePage.ruleCount - 1)
                event.accepted = true
            } else if (k === Qt.Key_Up) {
                schedulePage.cursor = Math.max(schedulePage.cursor - 1, 0)
                event.accepted = true
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
                schedulePage.toggleAndSync(schedulePage.cursor)
                event.accepted = true
            } else if (k === Qt.Key_Asterisk || k === Qt.Key_P) {
                schedulePage.loadPresetAndSync()
                event.accepted = true
            } else if (k === Qt.Key_NumberSign || k === Qt.Key_T) {
                schedulePage.syncNow()
                event.accepted = true
            } else if (k === Qt.Key_0 || k === Qt.Key_Delete || k === Qt.Key_Backspace) {
                schedulePage.removeFocused()
                event.accepted = true
            }
        }
    }

    // Compact header matching MainPage.
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 48

        Label {
            id: titleLabel
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            text: qsTr("Schedule")
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.highlightColor
        }
        Label {
            anchors { right: parent.right; rightMargin: 14; baseline: titleLabel.baseline }
            text: schedulePage.ruleCount === 1 ? qsTr("1 rule") : qsTr("%1 rules").arg(schedulePage.ruleCount)
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.secondaryColor
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: Theme.secondaryHighlightColor
        }
    }

    ListView {
        id: ruleList
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: softkeyBar.top; topMargin: 6 }
        clip: true
        model: scheduleManager.schedules
        currentIndex: schedulePage.cursor
        highlightMoveDuration: 100

        delegate: Item {
            width: ruleList.width
            height: 76
            readonly property bool focused: schedulePage.cursor === index

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                anchors.topMargin: 4; anchors.bottomMargin: 4
                radius: 6
                color: modelData.enabled ? Theme.rgba(Theme.highlightColor, 0.14) : "transparent"
                border.width: focused ? 3 : 1
                border.color: focused ? Theme.highlightColor : Theme.secondaryColor
            }

            Label {
                id: timeLabel
                anchors { left: parent.left; leftMargin: 22; verticalCenter: parent.verticalCenter }
                width: 78
                text: schedulePage.timeOf(modelData.onCalendar)
                font.pixelSize: Theme.fontSizeMedium
                color: modelData.enabled ? Theme.primaryColor : Theme.secondaryColor
            }

            Column {
                anchors {
                    left: timeLabel.right; leftMargin: 10
                    right: statePill.left; rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                spacing: 2
                Label {
                    width: parent.width
                    text: schedulePage.sceneName(modelData.ambienceUrl)
                    font.pixelSize: Theme.fontSizeSmall
                    color: focused ? Theme.highlightColor : Theme.primaryColor
                    truncationMode: TruncationMode.Elide
                }
                Label {
                    width: parent.width
                    text: modelData.label
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                    truncationMode: TruncationMode.Elide
                }
            }

            Rectangle {
                id: statePill
                anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                width: 52; height: 28; radius: 14
                color: modelData.enabled ? Theme.rgba(Theme.highlightColor, 0.25) : "transparent"
                border.width: 1
                border.color: modelData.enabled ? Theme.highlightColor : Theme.secondaryColor

                Label {
                    anchors.centerIn: parent
                    text: modelData.enabled ? qsTr("ON") : qsTr("OFF")
                    font.pixelSize: Theme.fontSizeTiny
                    color: modelData.enabled ? Theme.highlightColor : Theme.secondaryColor
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    schedulePage.cursor = index
                    schedulePage.toggleAndSync(index)
                    keyCatcher.forceActiveFocus()
                }
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - 48
            spacing: 10
            visible: schedulePage.ruleCount === 0

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("No scheduled switches")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.primaryColor
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: qsTr("Press * to load the Commodore Day/Night preset (VIC-20 at 08:00, C64 at 17:00, PET at 22:00).")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }
    }

    // Transient status toast above softkey bar
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: softkeyBar.top; margins: 8 }
        height: 36
        radius: 6
        visible: schedulePage.toastText.length > 0
        color: Theme.rgba(Theme.overlayBackgroundColor, 0.94)
        border.width: 1
        border.color: Theme.highlightColor

        Label {
            anchors { left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10; verticalCenter: parent.verticalCenter }
            horizontalAlignment: Text.AlignHCenter
            text: schedulePage.toastText
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.highlightColor
            truncationMode: TruncationMode.Elide
        }
    }

    // Bottom T9 keypad action bar matching MainPage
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
            onClicked: schedulePage.loadPresetAndSync()
            Row {
                anchors.centerIn: parent
                spacing: 6
                Label { text: "*"; font.pixelSize: Theme.fontSizeSmall; color: Theme.highlightColor }
                Label { text: qsTr("Preset"); font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.primaryColor }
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
            onClicked: schedulePage.syncNow()
            Row {
                anchors.centerIn: parent
                spacing: 6
                Label { text: "#"; font.pixelSize: Theme.fontSizeSmall; color: Theme.highlightColor }
                Label { text: qsTr("Sync"); font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.primaryColor }
            }
        }
    }
}
