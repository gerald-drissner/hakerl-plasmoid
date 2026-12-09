// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    readonly property int count: root.badgeCount
    // The badge counts tasks; with tasks switched off there is none.
    readonly property bool showBadge: root.tasksOn && String(root.cfg.badgeMode) !== "none"
                                      && (count > 0 || !root.cfg.hideBadgeWhenZero)
                                      && root.configured

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    activeFocusOnTab: true

    Accessible.name: Plasmoid.title
    Accessible.description: root.toolTipSubText
    Accessible.role: Accessible.Button

    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
            root.reload()
        } else {
            root.expanded = !root.expanded
        }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
            root.expanded = !root.expanded
            event.accepted = true
        }
    }

    Kirigami.Icon {
        id: icon
        anchors.fill: parent
        source: Plasmoid.icon
        active: compact.containsMouse
        opacity: root.configured && root.errorCode && !root.loadedOnce ? 0.5 : 1
    }

    Rectangle {
        id: badge
        visible: compact.showBadge
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.max(Kirigami.Units.iconSizes.small * 0.75, Math.round(parent.height * 0.45))
        width: Math.max(height, badgeLabel.implicitWidth + Kirigami.Units.smallSpacing)
        radius: height / 2
        color: root.counts.overdue > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor
        border.width: 1
        border.color: Kirigami.Theme.backgroundColor

        PlasmaComponents3.Label {
            id: badgeLabel
            anchors.centerIn: parent
            text: compact.count > 99 ? "99+" : String(compact.count)
            color: "white"
            font.bold: true
            font.pixelSize: Math.max(8, Math.round(badge.height * 0.7))
        }
    }

    PlasmaComponents3.BusyIndicator {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: Math.round(parent.width * 0.45)
        height: width
        visible: root.loading && !root.loadedOnce
        running: visible
    }
}
