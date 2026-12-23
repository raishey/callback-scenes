// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

import QtQuick 2.6
import Sailfish.Silica 1.0

// New Scene page: pick a picture, preview the 3:4 crop, tune light/dark text & name,
// then apply live (*) or export a noarch ambience pack (#).
//   Up/Down       move through pictures -> text theme -> name
//   Left/Right    toggle Light/Dark text theme
//   OK/Enter      select picture / toggle theme / edit name
//   *             Apply Now
//   #             Save Pack (exports .ambience + noarch .spec)
//   0 (or R)      rescan Pictures & SD card
Page {
    id: createPage

    property int focusIndex: 0      // picture list cursor
    property int controlIndex: 0    // 0 pictures, 1 text theme, 2 name
    property string selectedPath: ""
    property string selectedUrl: ""
    property var analysis: ({})
    property string schemeOverride: ""
    property string resultMessage: ""
    property bool resultIsError: false

    readonly property string effectiveScheme: schemeOverride !== "" ? schemeOverride
                                              : (analysis.colorScheme || "lightondark")

    function showToast(msg, isErr) {
        resultMessage = msg
        resultIsError = !!isErr
        toastTimer.restart()
    }

    function selectImage(i) {
        var imgs = ambiencePackager.images
        if (i < 0 || i >= imgs.length) return
        focusIndex = i
        selectedPath = imgs[i].path
        selectedUrl = imgs[i].url
        analysis = ambiencePackager.analyzeImage(selectedPath)
        schemeOverride = ""
        if (nameField.text.length === 0 || nameField.autoFilled)
            nameField.setAuto(imgs[i].name)
        if (!analysis.ok)
            showToast(analysis.error || qsTr("Could not read picture"), true)
    }

    function createNow() {
        if (selectedPath === "") { showToast(qsTr("Pick a picture first"), true); return }
        var r = ambiencePackager.createAndRegister(selectedPath, nameField.text, effectiveScheme,
                                                   analysis.highlightColor || "", true)
        showToast(r.ok ? qsTr("Applied %1").arg(nameField.text || "new scene")
                       : (r.error || qsTr("Failed")), !r.ok)
    }

    function exportBundle() {
        if (selectedPath === "") { showToast(qsTr("Pick a picture first"), true); return }
        var r = ambiencePackager.exportBundle(selectedPath, nameField.text, effectiveScheme,
                                              analysis.highlightColor || "")
        showToast(r.ok ? qsTr("Saved pack: %1").arg(r.slug || nameField.text)
                       : (r.error || qsTr("Export failed")), !r.ok)
    }

    function toggleScheme() {
        schemeOverride = effectiveScheme === "lightondark" ? "darkonlight" : "lightondark"
    }

    function activateControl() {
        if (controlIndex === 0) {
            selectImage(focusIndex)
            controlIndex = 1
        } else if (controlIndex === 1) {
            toggleScheme()
        } else if (controlIndex === 2) {
            nameField.forceActiveFocus()
            Qt.inputMethod.show()
        }
    }

    Timer {
        id: toastTimer
        interval: 3500
        onTriggered: resultMessage = ""
    }

    Component.onCompleted: {
        ambiencePackager.refreshImages()
        if (ambiencePackager.images.length > 0) selectImage(0)
        keyCatcher.forceActiveFocus()
    }

    onStatusChanged: if (status === PageStatus.Active) keyCatcher.forceActiveFocus()

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.onPressed: {
            var k = event.key
            if (nameField.activeFocus) {
                if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Back) {
                    nameField.focus = false
                    keyCatcher.forceActiveFocus()
                    event.accepted = true
                }
                return
            }
            if (k === Qt.Key_Down) {
                if (controlIndex === 0) {
                    if (focusIndex < ambiencePackager.images.length - 1) selectImage(focusIndex + 1)
                    else controlIndex = 1
                } else if (controlIndex < 2) {
                    controlIndex++
                }
                event.accepted = true
            } else if (k === Qt.Key_Up) {
                if (controlIndex === 0) {
                    if (focusIndex > 0) selectImage(focusIndex - 1)
                } else {
                    controlIndex--
                }
                event.accepted = true
            } else if (k === Qt.Key_Left || k === Qt.Key_Right) {
                if (controlIndex === 1) toggleScheme()
                event.accepted = true
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
                activateControl(); event.accepted = true
            } else if (k === Qt.Key_Asterisk) {
                createNow(); event.accepted = true
            } else if (k === Qt.Key_NumberSign) {
                exportBundle(); event.accepted = true
            } else if (k === Qt.Key_0 || k === Qt.Key_R) {
                ambiencePackager.refreshImages()
                if (ambiencePackager.images.length > 0) selectImage(0)
                showToast(qsTr("Found %1 pictures").arg(ambiencePackager.images.length), false)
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
            text: qsTr("New Scene")
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.highlightColor
        }
        Label {
            anchors { right: parent.right; rightMargin: 14; baseline: titleLabel.baseline }
            text: qsTr("%1 pictures").arg(ambiencePackager.images.length)
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.secondaryColor
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: Theme.secondaryHighlightColor
        }
    }

    // Left column: picture picker
    ListView {
        id: imageList
        anchors { left: parent.left; top: header.bottom; bottom: softkeyBar.top; topMargin: 4 }
        width: 196
        clip: true
        model: ambiencePackager.images
        currentIndex: createPage.focusIndex
        highlightMoveDuration: 100

        delegate: Item {
            width: imageList.width
            height: 54
            readonly property bool selected: index === createPage.focusIndex

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: 6; anchors.rightMargin: 4
                anchors.topMargin: 3; anchors.bottomMargin: 3
                radius: 6
                color: selected ? Theme.rgba(Theme.highlightColor, 0.16) : "transparent"
                border.width: selected && createPage.controlIndex === 0 ? 3 : (selected ? 1 : 0)
                border.color: Theme.highlightColor
            }
            Image {
                id: thumb
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                width: 34; height: 42
                fillMode: Image.PreserveAspectCrop
                source: modelData.url
                sourceSize.width: 68
                asynchronous: true
            }
            Label {
                anchors {
                    left: thumb.right; leftMargin: 8
                    right: parent.right; rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                text: modelData.name + (modelData.removable ? " (SD)" : "")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: selected ? Theme.highlightColor : Theme.primaryColor
                truncationMode: TruncationMode.Elide
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { createPage.selectImage(index); createPage.controlIndex = 0; keyCatcher.forceActiveFocus() }
            }
        }

        Label {
            anchors.centerIn: parent
            width: parent.width - 20
            visible: ambiencePackager.images.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: qsTr("No pictures in Pictures or SD card.\nPress 0 to rescan.")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
        }
    }

    // Subtle vertical divider
    Rectangle {
        anchors { left: imageList.right; top: header.bottom; bottom: softkeyBar.top; topMargin: 8; bottomMargin: 8 }
        width: 1
        color: Theme.secondaryColor
        opacity: 0.25
    }

    // Right column: 3:4 preview, palette pills, text theme, name
    Item {
        id: rightPane
        anchors { left: imageList.right; right: parent.right; top: header.bottom; bottom: softkeyBar.top; topMargin: 8 }

        // 3:4 preview matching the Callback 8020 display
        Rectangle {
            id: previewFrame
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top }
            width: 156; height: 208
            radius: 4
            color: "#111111"
            border.width: 2
            border.color: analysis.highlightColor || Theme.secondaryColor
            clip: true

            Image {
                anchors.fill: parent
                source: createPage.selectedUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - 16
                spacing: 6
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: nameField.text.length > 0 ? nameField.text : qsTr("Preview")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: createPage.effectiveScheme === "darkonlight" ? "#101020" : "#ffffff"
                    style: Text.Outline
                    styleColor: createPage.effectiveScheme === "darkonlight" ? "#ffffff" : "#000000"
                    truncationMode: TruncationMode.Elide
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 64; height: 4; radius: 2
                    color: analysis.highlightColor || "#8888ff"
                }
            }
        }

        // Clean extracted palette pills (no cryptic letters)
        Row {
            id: swatches
            anchors { horizontalCenter: parent.horizontalCenter; top: previewFrame.bottom; topMargin: 10 }
            spacing: 8
            Repeater {
                model: [
                    createPage.analysis.highlightColor,
                    createPage.analysis.primaryColor,
                    createPage.analysis.overlayBackgroundColor,
                    createPage.analysis.backgroundGlowColor
                ]
                delegate: Rectangle {
                    width: 34; height: 18; radius: 4
                    color: modelData || "#333333"
                    border.width: 1
                    border.color: Theme.secondaryColor
                }
            }
        }

        // Text contrast toggle
        Rectangle {
            id: schemeBox
            anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12
                      top: swatches.bottom; topMargin: 12 }
            height: 44
            radius: 6
            color: createPage.controlIndex === 1 ? Theme.rgba(Theme.highlightColor, 0.14) : "transparent"
            border.width: createPage.controlIndex === 1 ? 3 : 1
            border.color: createPage.controlIndex === 1 ? Theme.highlightColor : Theme.secondaryColor

            Label {
                anchors.centerIn: parent
                text: (createPage.effectiveScheme === "darkonlight" ? qsTr("Dark text") : qsTr("Light text"))
                      + (createPage.schemeOverride === "" ? qsTr(" (auto)") : "")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: createPage.controlIndex === 1 ? Theme.highlightColor : Theme.primaryColor
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { createPage.controlIndex = 1; createPage.toggleScheme(); keyCatcher.forceActiveFocus() }
            }
        }

        // Scene name input
        TextField {
            id: nameField
            property bool autoFilled: true
            anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12
                      top: schemeBox.bottom; topMargin: 8 }
            placeholderText: qsTr("Scene name")
            label: qsTr("Name")
            font.pixelSize: Theme.fontSizeExtraSmall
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
                visible: createPage.controlIndex === 2 && !nameField.activeFocus
                border.width: 3
                border.color: Theme.highlightColor
                radius: 6
            }
            Keys.onReturnPressed: finishEditing()
            Keys.onEnterPressed: finishEditing()
            function finishEditing() { focus = false; keyCatcher.forceActiveFocus() }
            onTextChanged: if (activeFocus) autoFilled = false
            function setAuto(t) { text = t; autoFilled = true }
        }
    }

    // Transient toast banner above softkey bar
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: softkeyBar.top; margins: 8 }
        height: 36
        radius: 6
        visible: createPage.resultMessage.length > 0
        color: Theme.rgba(Theme.overlayBackgroundColor, 0.94)
        border.width: 1
        border.color: createPage.resultIsError ? Theme.errorColor : Theme.highlightColor

        Label {
            anchors { left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10; verticalCenter: parent.verticalCenter }
            horizontalAlignment: Text.AlignHCenter
            text: createPage.resultMessage
            font.pixelSize: Theme.fontSizeExtraSmall
            color: createPage.resultIsError ? Theme.errorColor : Theme.highlightColor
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
            onClicked: createPage.createNow()
            Row {
                anchors.centerIn: parent
                spacing: 6
                Label { text: "*"; font.pixelSize: Theme.fontSizeSmall; color: Theme.highlightColor }
                Label { text: qsTr("Apply Now"); font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.primaryColor }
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
            onClicked: createPage.exportBundle()
            Row {
                anchors.centerIn: parent
                spacing: 6
                Label { text: "#"; font.pixelSize: Theme.fontSizeSmall; color: Theme.highlightColor }
                Label { text: qsTr("Save Pack"); font.pixelSize: Theme.fontSizeExtraSmall; color: Theme.primaryColor }
            }
        }
    }
}
