import QtQuick 2.6
import Sailfish.Silica 1.0

// Main page: list of installed ambiences, fully keypad-operable.
//   Up/Down        move focus
//   OK/Enter       apply focused ambience
//   1-9            apply ambience in that row instantly
//   C or *         open Create Ambience page
//   S or #         open Schedule page
//   R or 0         refresh list + active state
Page {
    id: mainPage

    readonly property int rowHeight: Math.round(Theme.itemSizeSmall * 0.8)

    function applyRow(index) {
        if (index < 0 || index >= ambienceManager.count) return
        var r = ambienceManager.applyIndex(index)
        statusText.text = r.ok ? qsTr("Applied: ") + ambienceManager.ambienceAt(index).displayName
                               : qsTr("Failed: ") + r.error
    }

    function openCreate() {
        pageStack.push(Qt.resolvedUrl("CreateAmbiencePage.qml"))
    }

    function openSchedule() {
        pageStack.push(Qt.resolvedUrl("SchedulePage.qml"))
    }

    function refreshAll() {
        ambienceManager.refresh()
        statusText.text = qsTr("Found %1 ambiences").arg(ambienceManager.count)
    }

    onStatusChanged: {
        if (status === PageStatus.Active) {
            ambienceManager.refreshActive()
            ambienceList.forceActiveFocus()
        }
    }

    // Compact header (standard PageHeader is too tall for 480x640 with keypad use).
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 84

        Label {
            id: titleLabel
            anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin; top: parent.top; topMargin: 6 }
            text: qsTr("Callback Scenes")
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.highlightColor
        }

        Rectangle {
            id: activeSwatch
            width: 22; height: 22; radius: 4
            anchors { right: activeLabel.left; rightMargin: 8; verticalCenter: activeLabel.verticalCenter }
            color: ambienceManager.activeHighlightColor
            border.color: Theme.primaryColor
            border.width: 1
        }
        Label {
            id: activeLabel
            anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; top: parent.top; topMargin: 8 }
            width: Math.min(implicitWidth, parent.width * 0.55)
            truncationMode: TruncationMode.ElideRight
            text: qsTr("Active: ") + ambienceManager.activeAmbienceName
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.primaryColor
        }
        Label {
            id: statusText
            anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin; right: parent.right
                      rightMargin: Theme.horizontalPageMargin; bottom: parent.bottom; bottomMargin: 4 }
            text: ambienceManager.lastError.length > 0 ? ambienceManager.lastError
                                                       : qsTr("%1 installed").arg(ambienceManager.count)
            font.pixelSize: Theme.fontSizeTiny
            color: ambienceManager.lastError.length > 0 ? Theme.errorColor : Theme.secondaryColor
            truncationMode: TruncationMode.ElideRight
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
        highlightMoveDuration: 120
        preferredHighlightBegin: rowHeight
        preferredHighlightEnd: height - rowHeight

        Keys.onPressed: {
            var k = event.key
            if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
                mainPage.applyRow(currentIndex); event.accepted = true
            } else if (k >= Qt.Key_1 && k <= Qt.Key_9) {
                mainPage.applyRow(k - Qt.Key_1); event.accepted = true
            } else if (k === Qt.Key_C || k === Qt.Key_Asterisk) {
                mainPage.openCreate(); event.accepted = true
            } else if (k === Qt.Key_S || k === Qt.Key_NumberSign) {
                mainPage.openSchedule(); event.accepted = true
            } else if (k === Qt.Key_R || k === Qt.Key_0) {
                mainPage.refreshAll(); event.accepted = true
            }
            // Up/Down/Left/Right are left to SilicaListView's default key navigation.
        }

        delegate: ListItem {
            id: row
            width: ambienceList.width
            height: mainPage.rowHeight
            readonly property bool focused: ListView.isCurrentItem && ambienceList.activeFocus
            readonly property bool isActive: modelData.ambienceUrl === ambienceManager.activeAmbience
                                             || modelData.wallpaperUrl === ambienceManager.activeAmbience

            onClicked: {
                ambienceList.currentIndex = index
                mainPage.applyRow(index)
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: 6
                color: row.isActive ? Theme.rgba(Theme.highlightColor, 0.18) : "transparent"
                border.width: row.focused ? 3 : 0
                border.color: Theme.highlightColor
            }

            Label {
                id: numberBadge
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                width: 22
                text: index < 9 ? (index + 1) : ""
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
            }

            Rectangle {
                id: swatch
                width: 40; height: 40; radius: 6
                anchors { left: numberBadge.right; leftMargin: 4; verticalCenter: parent.verticalCenter }
                color: modelData.highlightColor
                border.width: 2
                border.color: modelData.colorScheme === "darkonlight" ? "#ffffff" : "#000000"
            }

            Column {
                anchors { left: swatch.right; leftMargin: 12; right: activeMark.left; rightMargin: 6
                          verticalCenter: parent.verticalCenter }
                Label {
                    width: parent.width
                    text: modelData.displayName
                    font.pixelSize: Theme.fontSizeSmall
                    color: row.focused ? Theme.highlightColor : Theme.primaryColor
                    truncationMode: TruncationMode.ElideRight
                }
                Label {
                    width: parent.width
                    text: modelData.slug + (modelData.source === "user" ? "  •  " + qsTr("created") : "")
                    font.pixelSize: Theme.fontSizeTiny
                    color: Theme.secondaryColor
                    truncationMode: TruncationMode.ElideRight
                }
            }

            Label {
                id: activeMark
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: row.isActive ? "●" : ""
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
            }
        }

        ViewPlaceholder {
            enabled: ambienceManager.count === 0
            text: qsTr("No ambiences found")
            hintText: qsTr("Press C to create one from a picture")
        }
    }

    // Bottom softkey hint bar.
    Rectangle {
        id: softkeyBar
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 40
        color: Theme.rgba(Theme.overlayBackgroundColor, 0.9)

        Row {
            anchors.centerIn: parent
            spacing: 18
            Repeater {
                model: [
                    { key: "[OK]", label: qsTr("Apply"), action: "apply" },
                    { key: "[C]",  label: qsTr("Create"), action: "create" },
                    { key: "[S]",  label: qsTr("Schedule"), action: "schedule" }
                ]
                delegate: MouseArea {
                    width: hintRow.implicitWidth
                    height: softkeyBar.height
                    onClicked: {
                        if (modelData.action === "apply") mainPage.applyRow(ambienceList.currentIndex)
                        else if (modelData.action === "create") mainPage.openCreate()
                        else mainPage.openSchedule()
                    }
                    Row {
                        id: hintRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Label { text: modelData.key; font.pixelSize: Theme.fontSizeTiny; color: Theme.highlightColor }
                        Label { text: modelData.label; font.pixelSize: Theme.fontSizeTiny; color: Theme.primaryColor }
                    }
                }
            }
        }
    }
}
