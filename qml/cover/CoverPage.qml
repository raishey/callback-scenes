// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

import QtQuick 2.6
import Sailfish.Silica 1.0

CoverBackground {
    CoverActionList {
        id: coverActions
        CoverAction {
            iconSource: "image://theme/icon-cover-next"
            onTriggered: ambienceManager.applyNextAmbience()
        }
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - 16
        spacing: 8

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Callback Scenes")
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.secondaryColor
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 48; height: 48; radius: 8
            color: ambienceManager.activeHighlightColor
            border.width: 2
            border.color: Theme.primaryColor
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: ambienceManager.activeAmbienceName
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.primaryColor
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Next ▸")
            font.pixelSize: Theme.fontSizeTiny
            color: Theme.highlightColor
        }
    }

}
