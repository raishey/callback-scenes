// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

import QtQuick 2.6
import Sailfish.Silica 1.0

// Edit / Add Schedule Rule page, designed for 480x640 T9 keypad.
//   Up/Down       move between Time, Scene, Status, Label
//   Left/Right    step Time (+/- 15m), cycle Scene, or toggle ON/OFF
//   1 / 3         step Hour (-1 / +1) when Time is focused
//   4 / 6         step Minute (-5 / +5) when Time is focused
//   OK/Enter      toggle Status or edit Label (or cycle Scene / step Time +15m)
//   *             Save & Sync timers
//   #             Delete rule (when editing an existing rule)
Page {
    id: editRulePage

    signal ruleSaved(string savedId)

    // Empty ruleId means creating a new rule.
    property string ruleId: ""
    property string initialLabel: ""
    property string initialAmbienceUrl: ""
    property string initialOnCalendar: "*-*-* 09:00:00"
    property bool initialEnabled: true

    property int rowCursor: 0       // 0 Time, 1 Scene, 2 Status, 3 Label
    property int hourVal: 9
    property int minuteVal: 0
    property int sceneIndex: 0
    property bool ruleEnabled: true
    property string errorText: ""

    readonly property bool isNew: ruleId.length === 0

    function pad2(n) {
        return n < 10 ? ("0" + n) : String(n)
    }

    function formattedTime() {
        return pad2(hourVal) + ":" + pad2(minuteVal)
    }

    function stepMinutes(delta) {
        var total = (hourVal * 60 + minuteVal + delta) % 1440
        if (total < 0) total += 1440
        hourVal = Math.floor(total / 60)
        minuteVal = total % 60
    }

    function stepScene(delta) {
        var n = ambienceManager.count
        if (n <= 0) return
        sceneIndex = (sceneIndex + delta) % n
        if (sceneIndex < 0) sceneIndex += n
    }

    readonly property var selectedScene: ambienceManager.count > 0 ? ambienceManager.ambienceAt(sceneIndex) : null

    function currentScene() {
        return selectedScene
    }

    function defaultLabelForTime() {
        if (hourVal >= 5 && hourVal < 12) return qsTr("Morning")
        if (hourVal >= 12 && hourVal < 17) return qsTr("Afternoon")
        if (hourVal >= 17 && hourVal < 21) return qsTr("Evening")
        return qsTr("Night")
    }

    function saveRule() {
        var s = currentScene()
        if (!s || !s.ambienceUrl) {
            errorText = qsTr("No scene selected")
            return
        }
        var lbl = labelField.text.trim()
        if (lbl.length === 0) lbl = defaultLabelForTime()
        var cal = "*-*-* " + pad2(hourVal) + ":" + pad2(minuteVal) + ":00"
        var savedId = scheduleManager.setRule(ruleId, lbl, s.ambienceUrl, cal, ruleEnabled)
        if (!savedId || savedId.length === 0) {
            errorText = scheduleManager.status || qsTr("Could not save rule")
            return
        }
        scheduleManager.syncSystemdTimers()
        ruleSaved(savedId)
        pageStack.pop()
    }

    function deleteRule() {
        if (isNew) {
            pageStack.pop()
            return
        }
        scheduleManager.removeRule(ruleId)
        scheduleManager.syncSystemdTimers()
        pageStack.pop()
    }

    Component.onCompleted: {
        // Parse initialOnCalendar "*-*-* HH:MM:SS"
        var parts = (initialOnCalendar || "*-*-* 09:00:00").split(" ")
        if (parts.length >= 2) {
            var hm = parts[1].split(":")
            if (hm.length >= 2) {
                var h = parseInt(hm[0], 10)
                var m = parseInt(hm[1], 10)
                if (!isNaN(h) && h >= 0 && h < 24) hourVal = h
                if (!isNaN(m) && m >= 0 && m < 60) minuteVal = m
            }
        }
        ruleEnabled = initialEnabled
        var idx = initialAmbienceUrl.length > 0 ? ambienceManager.indexOfUrl(initialAmbienceUrl) : -1
        sceneIndex = idx >= 0 ? idx : 0
        labelField.text = initialLabel
        keyCatcher.forceActiveFocus()
    }

    onStatusChanged: if (status === PageStatus.Active) keyCatcher.forceActiveFocus()

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.onPressed: {
            var k = event.key
            if (labelField.activeFocus) {
                if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Back) {
                    labelField.focus = false
                    keyCatcher.forceActiveFocus()
                    event.accepted = true
                }
                return
            }
            if (k === Qt.Key_Down) {
                editRulePage.rowCursor = Math.min(editRulePage.rowCursor + 1, 3)
                event.accepted = true
            } else if (k === Qt.Key_Up) {
                editRulePage.rowCursor = Math.max(editRulePage.rowCursor - 1, 0)
                event.accepted = true
            } else if (k === Qt.Key_Left) {
                if (editRulePage.rowCursor === 0) editRulePage.stepMinutes(-15)
                else if (editRulePage.rowCursor === 1) editRulePage.stepScene(-1)
                else if (editRulePage.rowCursor === 2) editRulePage.ruleEnabled = !editRulePage.ruleEnabled
                event.accepted = true
            } else if (k === Qt.Key_Right) {
                if (editRulePage.rowCursor === 0) editRulePage.stepMinutes(15)
                else if (editRulePage.rowCursor === 1) editRulePage.stepScene(1)
                else if (editRulePage.rowCursor === 2) editRulePage.ruleEnabled = !editRulePage.ruleEnabled
                event.accepted = true
            } else if (k === Qt.Key_1 && editRulePage.rowCursor === 0) {
                editRulePage.stepMinutes(-60); event.accepted = true
            } else if (k === Qt.Key_3 && editRulePage.rowCursor === 0) {
                editRulePage.stepMinutes(60); event.accepted = true
            } else if (k === Qt.Key_4 && editRulePage.rowCursor === 0) {
                editRulePage.stepMinutes(-5); event.accepted = true
            } else if (k === Qt.Key_6 && editRulePage.rowCursor === 0) {
                editRulePage.stepMinutes(5); event.accepted = true
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
                if (editRulePage.rowCursor === 0) editRulePage.stepMinutes(15)
                else if (editRulePage.rowCursor === 1) editRulePage.stepScene(1)
                else if (editRulePage.rowCursor === 2) editRulePage.ruleEnabled = !editRulePage.ruleEnabled
                else if (editRulePage.rowCursor === 3) { labelField.forceActiveFocus(); Qt.inputMethod.show() }
                event.accepted = true
            } else if (k === Qt.Key_Asterisk) {
                editRulePage.saveRule(); event.accepted = true
            } else if (k === Qt.Key_NumberSign) {
                editRulePage.deleteRule(); event.accepted = true
            }
        }
    }

    // Header
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 48

        Label {
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            text: editRulePage.isNew ? qsTr("New Rule") : qsTr("Edit Rule")
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.highlightColor
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: Theme.secondaryHighlightColor
        }
    }

    Column {
        anchors {
            left: parent.left; right: parent.right
            top: header.bottom; topMargin: 12
            leftMargin: 12; rightMargin: 12
        }
        spacing: 12

        // Row 0: Time picker
        Rectangle {
            width: parent.width
            height: 92
            radius: 6
            color: editRulePage.rowCursor === 0 ? Theme.rgba(Theme.highlightColor, 0.14) : "transparent"
            border.width: editRulePage.rowCursor === 0 ? 3 : 1
            border.color: editRulePage.rowCursor === 0 ? Theme.highlightColor : Theme.secondaryColor

            Label {
                anchors { left: parent.left; leftMargin: 12; top: parent.top; topMargin: 6 }
                text: qsTr("Time")
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryColor
            }
            Label {
                anchors { right: parent.right; rightMargin: 12; top: parent.top; topMargin: 6 }
                text: qsTr("←→ 15m  1/3 hr  4/6 5m")
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryColor
            }
            Row {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 }
                spacing: 24
                Label {
                    text: "◂"
                    font.pixelSize: Theme.fontSizeLarge
                    color: Theme.highlightColor
                    MouseArea { anchors.fill: parent; onClicked: { editRulePage.rowCursor = 0; editRulePage.stepMinutes(-15) } }
                }
                Label {
                    text: editRulePage.formattedTime()
                    font.pixelSize: Theme.fontSizeLarge
                    color: Theme.primaryColor
                }
                Label {
                    text: "▸"
                    font.pixelSize: Theme.fontSizeLarge
                    color: Theme.highlightColor
                    MouseArea { anchors.fill: parent; onClicked: { editRulePage.rowCursor = 0; editRulePage.stepMinutes(15) } }
                }
            }
        }

        // Row 1: Scene picker
        Rectangle {
            width: parent.width
            height: 86
            radius: 6
            color: editRulePage.rowCursor === 1 ? Theme.rgba(Theme.highlightColor, 0.14) : "transparent"
            border.width: editRulePage.rowCursor === 1 ? 3 : 1
            border.color: editRulePage.rowCursor === 1 ? Theme.highlightColor : Theme.secondaryColor

            Label {
                anchors { left: parent.left; leftMargin: 12; top: parent.top; topMargin: 6 }
                text: qsTr("Scene")
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryColor
            }
            Label {
                anchors { right: parent.right; rightMargin: 12; top: parent.top; topMargin: 6 }
                text: ambienceManager.count > 0 ? ((editRulePage.sceneIndex + 1) + " / " + ambienceManager.count) : "0"
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryColor
            }

            Item {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 10; leftMargin: 12; rightMargin: 12 }
                height: 36

                Label {
                    id: prevSceneBtn
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    text: "◂"
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.highlightColor
                    MouseArea { anchors.fill: parent; onClicked: { editRulePage.rowCursor = 1; editRulePage.stepScene(-1) } }
                }
                Rectangle {
                    id: sceneSwatch
                    anchors { left: prevSceneBtn.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    width: 28; height: 28; radius: 5
                    color: {
                        var s = editRulePage.currentScene()
                        return s ? s.highlightColor : "#666666"
                    }
                    border.width: 2
                    border.color: Theme.primaryColor
                }
                Label {
                    anchors {
                        left: sceneSwatch.right; leftMargin: 10
                        right: nextSceneBtn.left; rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    text: {
                        var s = editRulePage.currentScene()
                        return s ? s.displayName : qsTr("No scenes installed")
                    }
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primaryColor
                    truncationMode: TruncationMode.Elide
                }
                Label {
                    id: nextSceneBtn
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "▸"
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.highlightColor
                    MouseArea { anchors.fill: parent; onClicked: { editRulePage.rowCursor = 1; editRulePage.stepScene(1) } }
                }
            }
        }

        // Row 2: Enabled toggle
        Rectangle {
            width: parent.width
            height: 60
            radius: 6
            color: editRulePage.rowCursor === 2 ? Theme.rgba(Theme.highlightColor, 0.14) : "transparent"
            border.width: editRulePage.rowCursor === 2 ? 3 : 1
            border.color: editRulePage.rowCursor === 2 ? Theme.highlightColor : Theme.secondaryColor

            Label {
                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                text: qsTr("Enabled")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.primaryColor
            }
            Rectangle {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                width: 64; height: 30; radius: 15
                color: editRulePage.ruleEnabled ? Theme.rgba(Theme.highlightColor, 0.28) : "transparent"
                border.width: 1
                border.color: editRulePage.ruleEnabled ? Theme.highlightColor : Theme.secondaryColor
                Label {
                    anchors.centerIn: parent
                    text: editRulePage.ruleEnabled ? qsTr("ON") : qsTr("OFF")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: editRulePage.ruleEnabled ? Theme.highlightColor : Theme.secondaryColor
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { editRulePage.rowCursor = 2; editRulePage.ruleEnabled = !editRulePage.ruleEnabled }
            }
        }

        // Row 3: Optional label
        TextField {
            id: labelField
            width: parent.width
            placeholderText: editRulePage.defaultLabelForTime()
            label: qsTr("Label (optional)")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.primaryColor
            Rectangle {
                anchors.fill: parent
                z: -1
                radius: 6
                color: Theme.rgba(Theme.primaryColor, 0.06)
            }
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                visible: editRulePage.rowCursor === 3 && !labelField.activeFocus
                border.width: 3
                border.color: Theme.highlightColor
                radius: 6
            }
            Keys.onReturnPressed: { focus = false; keyCatcher.forceActiveFocus() }
            Keys.onEnterPressed: { focus = false; keyCatcher.forceActiveFocus() }
        }

        Label {
            width: parent.width
            visible: editRulePage.errorText.length > 0
            text: editRulePage.errorText
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.errorColor
            horizontalAlignment: Text.AlignHCenter
        }
    }

    // Bottom T9 keypad bar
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
            onClicked: editRulePage.saveRule()
            Row {
                anchors.centerIn: parent
                spacing: 6
                Label { text: "*"; font.pixelSize: Theme.fontSizeSmall; color: Theme.highlightColor }
                Label { text: qsTr("Save"); font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.primaryColor }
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
            onClicked: editRulePage.deleteRule()
            Row {
                anchors.centerIn: parent
                spacing: 6
                Label { text: "#"; font.pixelSize: Theme.fontSizeSmall; color: Theme.highlightColor }
                Label { text: editRulePage.isNew ? qsTr("Cancel") : qsTr("Delete"); font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.primaryColor }
            }
        }
    }
}
