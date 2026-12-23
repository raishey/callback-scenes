import QtQuick 2.6
import Sailfish.Silica 1.0

// Create Ambience page: pick a picture, preview the 3:4 crop, review the
// extracted palette, then create/apply or export an RPM bundle.
//
// Focus order: image list -> color scheme -> name -> Create & Apply -> Export -> Back
//   Left/Right on scheme   toggle lightondark / darkonlight
//   OK on image            analyse it and move to the options
//   * / #                  jump to Create & Apply / Export
Page {
    id: createPage

    property int focusIndex: 0          // image cursor
    property int controlIndex: 0        // 0 list, 1 scheme, 2 name, 3 create, 4 export, 5 back
    property string selectedPath: ""
    property string selectedUrl: ""
    property var analysis: ({})
    property string schemeOverride: ""
    property string resultMessage: ""

    readonly property string effectiveScheme: schemeOverride !== "" ? schemeOverride
                                              : (analysis.colorScheme || "lightondark")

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
        resultMessage = analysis.ok ? "" : (analysis.error || qsTr("Could not analyse image"))
    }

    function createNow() {
        if (selectedPath === "") { resultMessage = qsTr("Pick a picture first"); return }
        var r = ambiencePackager.createAndRegister(selectedPath, nameField.text, effectiveScheme,
                                                   analysis.highlightColor || "", true)
        resultMessage = r.ok ? (r.message || qsTr("Created")) : (r.error || qsTr("Failed"))
    }

    function exportBundle() {
        if (selectedPath === "") { resultMessage = qsTr("Pick a picture first"); return }
        var r = ambiencePackager.exportBundle(selectedPath, nameField.text, effectiveScheme,
                                              analysis.highlightColor || "")
        resultMessage = r.ok ? qsTr("Bundle exported: %1").arg(r.exportDir) : (r.error || qsTr("Failed"))
    }

    function toggleScheme() {
        schemeOverride = effectiveScheme === "lightondark" ? "darkonlight" : "lightondark"
    }

    function activateControl() {
        switch (controlIndex) {
        case 0: selectImage(focusIndex); controlIndex = 1; break
        case 1: toggleScheme(); break
        case 2: nameField.forceActiveFocus(); Qt.inputMethod.show(); break
        case 3: createNow(); break
        case 4: exportBundle(); break
        case 5: pageStack.pop(); break
        }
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
            var editing = nameField.activeFocus
            if (editing) {
                if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Back) {
                    nameField.focus = false
                    keyCatcher.forceActiveFocus()
                    createPage.controlIndex = 3
                    event.accepted = true
                }
                return
            }
            if (k === Qt.Key_Down) {
                if (controlIndex === 0) {
                    if (focusIndex < ambiencePackager.images.length - 1) selectImage(focusIndex + 1)
                    else controlIndex = 1
                } else if (controlIndex < 5) {
                    controlIndex = (controlIndex === 3 || controlIndex === 4) ? 5 : controlIndex + 1
                }
                event.accepted = true
            } else if (k === Qt.Key_Up) {
                if (controlIndex === 0) {
                    if (focusIndex > 0) selectImage(focusIndex - 1)
                } else if (controlIndex === 1) {
                    controlIndex = 0
                } else if (controlIndex === 5) {
                    controlIndex = 3
                } else {
                    controlIndex--
                }
                event.accepted = true
            } else if (k === Qt.Key_Left || k === Qt.Key_Right) {
                if (controlIndex === 1) toggleScheme()
                else if (controlIndex === 3) controlIndex = 4
                else if (controlIndex === 4) controlIndex = 3
                event.accepted = true
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
                activateControl(); event.accepted = true
            } else if (k === Qt.Key_Asterisk) {
                createNow(); event.accepted = true
            } else if (k === Qt.Key_NumberSign) {
                exportBundle(); event.accepted = true
            } else if (k === Qt.Key_R) {
                ambiencePackager.refreshImages(); event.accepted = true
            }
        }
    }

    Label {
        id: title
        anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin; top: parent.top; topMargin: 6 }
        text: qsTr("Callback Scenes · Create")
        font.pixelSize: Theme.fontSizeMedium
        color: Theme.highlightColor
    }

    // Image picker list (left column)
    ListView {
        id: imageList
        anchors { left: parent.left; top: title.bottom; topMargin: 6; bottom: hintBar.top }
        width: 200
        clip: true
        model: ambiencePackager.images
        currentIndex: createPage.focusIndex
        highlightMoveDuration: 100

        delegate: Item {
            width: imageList.width
            height: 52
            readonly property bool cursor: index === createPage.focusIndex
            Rectangle {
                anchors.fill: parent; anchors.margins: 3; radius: 5
                color: cursor ? Theme.rgba(Theme.highlightColor, 0.15) : "transparent"
                border.width: cursor && createPage.controlIndex === 0 ? 3 : (cursor ? 1 : 0)
                border.color: Theme.highlightColor
            }
            Image {
                id: thumb
                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                width: 36; height: 44
                fillMode: Image.PreserveAspectCrop
                source: modelData.url
                sourceSize.width: 72
                asynchronous: true
            }
            Label {
                anchors { left: thumb.right; leftMargin: 6; right: parent.right; rightMargin: 6
                          verticalCenter: parent.verticalCenter }
                text: modelData.fileName + (modelData.removable ? " (SD)" : "")
                font.pixelSize: Theme.fontSizeTiny
                color: cursor ? Theme.highlightColor : Theme.primaryColor
                elide: Text.ElideMiddle
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { createPage.selectImage(index); createPage.controlIndex = 0; keyCatcher.forceActiveFocus() }
            }
        }

        Label {
            anchors.centerIn: parent
            width: parent.width - 16
            visible: ambiencePackager.images.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: qsTr("No pictures in ~/Pictures or on SD card. Press R to rescan.")
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.secondaryColor
        }
    }

    // Right column: 3:4 preview, palette, options
    Item {
        id: rightPane
        anchors { left: imageList.right; right: parent.right; top: title.bottom; topMargin: 6; bottom: actionsSpacer.top }

        // 3:4 preview of the centre crop that the 480x640 screen shows
        Rectangle {
            id: previewFrame
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 2 }
            width: 150; height: 200
            color: "black"
            border.width: 2
            border.color: analysis.highlightColor || Theme.secondaryColor
            clip: true

            Image {
                id: preview
                anchors.fill: parent
                source: createPage.selectedUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - 12
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: nameField.text
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: createPage.effectiveScheme === "darkonlight" ? "#101020" : "#ffffff"
                    style: Text.Outline
                    styleColor: createPage.effectiveScheme === "darkonlight" ? "#ffffff" : "#000000"
                    elide: Text.ElideRight
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 60; height: 4; radius: 2
                    color: analysis.highlightColor || "#8888ff"
                }
            }
        }

        // Palette swatches
        Row {
            id: swatches
            anchors { horizontalCenter: parent.horizontalCenter; top: previewFrame.bottom; topMargin: 6 }
            spacing: 4
            Repeater {
                model: [
                    { c: createPage.analysis.highlightColor, n: "H" },
                    { c: createPage.analysis.primaryColor, n: "P" },
                    { c: createPage.analysis.overlayBackgroundColor, n: "O" },
                    { c: createPage.analysis.backgroundGlowColor, n: "G" },
                    { c: createPage.analysis.highlightBackgroundColor, n: "B" }
                ]
                delegate: Rectangle {
                    width: 40; height: 26; radius: 4
                    color: modelData.c || "#333333"
                    border.width: 1; border.color: Theme.secondaryColor
                    Label {
                        anchors.centerIn: parent
                        text: modelData.n
                        font.pixelSize: Theme.fontSizeTiny
                        color: "#ffffff"
                        style: Text.Outline
                        styleColor: "#000000"
                    }
                }
            }
        }

        // Scheme toggle
        Rectangle {
            id: schemeBox
            anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8
                      top: swatches.bottom; topMargin: 6 }
            height: 40
            radius: 5
            color: "transparent"
            border.width: createPage.controlIndex === 1 ? 3 : 1
            border.color: createPage.controlIndex === 1 ? Theme.highlightColor : Theme.secondaryColor
            Label {
                anchors.centerIn: parent
                text: qsTr("Scheme: ") + createPage.effectiveScheme + (createPage.schemeOverride === "" ? qsTr(" (auto)") : "")
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.primaryColor
            }
            MouseArea { anchors.fill: parent; onClicked: { createPage.controlIndex = 1; createPage.toggleScheme() } }
        }

        TextField {
            id: nameField
            property bool autoFilled: true
            anchors { left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8; top: schemeBox.bottom }
            placeholderText: qsTr("Display name")
            label: qsTr("Name")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.primaryColor
            // Keep a visible box even when Silica styling differs; helps keypad users see the field.
            Rectangle {
                anchors.fill: parent
                z: -1
                radius: 4
                color: Theme.rgba(Theme.primaryColor, 0.06)
            }
            // OK / Enter while editing the name returns focus to the page controls.
            Keys.onReturnPressed: finishEditing()
            Keys.onEnterPressed: finishEditing()
            function finishEditing() { focus = false; keyCatcher.forceActiveFocus(); createPage.controlIndex = 3 }
            onTextChanged: if (activeFocus) autoFilled = false
            function setAuto(t) { text = t; autoFilled = true }
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                visible: createPage.controlIndex === 2 && !nameField.activeFocus
                border.width: 3
                border.color: Theme.highlightColor
                radius: 4
            }
        }
    }

    Item {
        id: actionsSpacer
        anchors { left: parent.left; right: parent.right; bottom: hintBar.top }
        height: 0
    }

    Rectangle {
        id: hintBar
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 118
        color: Theme.rgba(Theme.overlayBackgroundColor, 0.9)

        Label {
            id: resultLabel
            anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 3
                      leftMargin: 8; rightMargin: 8 }
            height: 32
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 2
            elide: Text.ElideRight
            text: createPage.resultMessage
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.highlightColor
        }

        Row {
            id: buttonRow
            anchors { left: parent.left; right: parent.right; top: resultLabel.bottom; topMargin: 2
                      leftMargin: 8; rightMargin: 8 }
            spacing: 6
            Repeater {
                model: [
                    { label: qsTr("[*] Create & Apply Now"), idx: 3 },
                    { label: qsTr("[#] Export RPM Bundle"), idx: 4 }
                ]
                delegate: Rectangle {
                    width: (buttonRow.width - 6) / 2
                    height: 40
                    radius: 5
                    color: Theme.rgba(Theme.highlightColor, 0.12)
                    border.width: createPage.controlIndex === modelData.idx ? 3 : 1
                    border.color: createPage.controlIndex === modelData.idx ? Theme.highlightColor : Theme.secondaryColor
                    Label {
                        anchors.centerIn: parent
                        width: parent.width - 6
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.label
                        font.pixelSize: Theme.fontSizeTiny
                        color: Theme.primaryColor
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            createPage.controlIndex = modelData.idx
                            if (modelData.idx === 3) createPage.createNow(); else createPage.exportBundle()
                            keyCatcher.forceActiveFocus()
                        }
                    }
                }
            }
        }

        Label {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 3
                      leftMargin: 8; rightMargin: 8 }
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("↑↓ Pick  OK Select  ←→ Scheme  Back")
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.secondaryColor
        }
    }
}
