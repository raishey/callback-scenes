import QtQuick 2.6
import Sailfish.Silica 1.0

// Schedule page.
//   Up/Down     move between rules and the two action buttons
//   OK/Enter    toggle enable/disable on the focused rule, or activate a button
//   * / P       load the Commodore Classics Day/Night preset
//   # / T       sync systemd user timers
//   Delete      remove the focused rule
Page {
    id: schedulePage

    // Rows: [0 .. n-1] rules, [n] preset button, [n+1] sync button
    property int cursor: 0
    readonly property int ruleCount: scheduleManager.schedules.length

    function clampCursor() {
        if (cursor > ruleCount + 1) cursor = ruleCount + 1
        if (cursor < 0) cursor = 0
    }

    function activate() {
        if (cursor < ruleCount) scheduleManager.toggleEnabled(cursor)
        else if (cursor === ruleCount) scheduleManager.loadCommodorePreset()
        else scheduleManager.syncSystemdTimers()
    }

    function timeOf(cal) {
        // "*-*-* 08:00:00" -> "08:00"
        var parts = (cal || "").split(" ")
        if (parts.length < 2) return cal
        return parts[1].split(":").slice(0, 2).join(":")
    }

    function ambienceName(url) {
        var i = ambienceManager.indexOfUrl(url)
        if (i >= 0) return ambienceManager.ambienceAt(i).displayName
        var s = (url || "").split("/")
        return s.length > 1 ? s[s.length - 2] : url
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
                schedulePage.cursor = Math.min(schedulePage.cursor + 1, schedulePage.ruleCount + 1)
                event.accepted = true
            } else if (k === Qt.Key_Up) {
                schedulePage.cursor = Math.max(schedulePage.cursor - 1, 0)
                event.accepted = true
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
                schedulePage.activate(); event.accepted = true
            } else if (k === Qt.Key_Asterisk || k === Qt.Key_P) {
                scheduleManager.loadCommodorePreset(); event.accepted = true
            } else if (k === Qt.Key_NumberSign || k === Qt.Key_T) {
                scheduleManager.syncSystemdTimers(); event.accepted = true
            } else if (k === Qt.Key_Delete || k === Qt.Key_Backspace) {
                if (schedulePage.cursor < schedulePage.ruleCount) {
                    scheduleManager.removeRule(scheduleManager.schedules[schedulePage.cursor].id)
                    schedulePage.clampCursor()
                }
                event.accepted = true
            }
        }
    }

    Label {
        id: title
        anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin; top: parent.top; topMargin: 6 }
        text: qsTr("Callback Scenes · Schedule")
        font.pixelSize: Theme.fontSizeMedium
        color: Theme.highlightColor
    }

    ListView {
        id: ruleList
        anchors { left: parent.left; right: parent.right; top: title.bottom; topMargin: 6; bottom: buttonColumn.top; bottomMargin: 4 }
        clip: true
        model: scheduleManager.schedules
        currentIndex: Math.min(schedulePage.cursor, Math.max(0, schedulePage.ruleCount - 1))

        delegate: Item {
            width: ruleList.width
            height: 64
            readonly property bool focused: schedulePage.cursor === index

            Rectangle {
                anchors.fill: parent; anchors.margins: 4; radius: 6
                color: modelData.enabled ? Theme.rgba(Theme.highlightColor, 0.12) : "transparent"
                border.width: focused ? 3 : 1
                border.color: focused ? Theme.highlightColor : Theme.secondaryColor
            }
            Label {
                id: timeLabel
                anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                width: 76
                horizontalAlignment: Text.AlignLeft
                text: schedulePage.timeOf(modelData.onCalendar)
                font.pixelSize: Theme.fontSizeMedium
                color: modelData.enabled ? Theme.primaryColor : Theme.secondaryColor
            }
            Column {
                anchors { left: parent.left; leftMargin: 104; right: stateLabel.left; rightMargin: 6
                          verticalCenter: parent.verticalCenter }
                Label {
                    width: parent.width
                    text: modelData.label
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: focused ? Theme.highlightColor : Theme.primaryColor
                    truncationMode: TruncationMode.ElideRight
                }
                Label {
                    width: parent.width
                    text: schedulePage.ambienceName(modelData.ambienceUrl)
                    font.pixelSize: Theme.fontSizeTiny
                    color: Theme.secondaryColor
                    truncationMode: TruncationMode.ElideRight
                }
            }
            Label {
                id: stateLabel
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                text: modelData.enabled ? qsTr("ON") : qsTr("OFF")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: modelData.enabled ? Theme.highlightColor : Theme.secondaryColor
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { schedulePage.cursor = index; scheduleManager.toggleEnabled(index); keyCatcher.forceActiveFocus() }
            }
        }

        Label {
            anchors.centerIn: parent
            width: parent.width - 32
            visible: schedulePage.ruleCount === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: qsTr("No scheduled switches yet.\nPress * to load the Commodore preset.")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
        }
    }

    Column {
        id: buttonColumn
        anchors { left: parent.left; right: parent.right; bottom: statusArea.top; leftMargin: 8; rightMargin: 8 }
        spacing: 6

        Repeater {
            model: [
                { label: qsTr("[*] Load Commodore Classics Day/Night Preset"), offset: 0 },
                { label: qsTr("[#] Sync Timers"), offset: 1 }
            ]
            delegate: Rectangle {
                width: buttonColumn.width
                height: 44
                radius: 6
                color: Theme.rgba(Theme.highlightColor, 0.10)
                border.width: schedulePage.cursor === schedulePage.ruleCount + modelData.offset ? 3 : 1
                border.color: schedulePage.cursor === schedulePage.ruleCount + modelData.offset ? Theme.highlightColor : Theme.secondaryColor
                Label {
                    anchors.centerIn: parent
                    width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData.label
                    font.pixelSize: Theme.fontSizeTiny
                    color: Theme.primaryColor
                    elide: Text.ElideRight
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        schedulePage.cursor = schedulePage.ruleCount + modelData.offset
                        if (modelData.offset === 0) scheduleManager.loadCommodorePreset()
                        else scheduleManager.syncSystemdTimers()
                        keyCatcher.forceActiveFocus()
                    }
                }
            }
        }
    }

    Rectangle {
        id: statusArea
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 72
        color: Theme.rgba(Theme.overlayBackgroundColor, 0.9)
        Label {
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 8; rightMargin: 8; topMargin: 3 }
            height: 46
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            text: scheduleManager.status
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.highlightColor
        }
        Label {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 2 }
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("↑↓ Move  OK Toggle  * Preset  # Sync")
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.secondaryColor
        }
    }
}
