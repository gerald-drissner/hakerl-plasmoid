// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Coloured dot for the sync state. The ring around it fills up until the
// next automatic sync. Click: sync now.

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Item {
    id: indicator

    // "ok", "busy", "stale", "error"
    property string syncState: "ok"
    property real progress: 0
    property string tooltip: ""
    signal clicked()

    implicitWidth: Kirigami.Units.iconSizes.small
    implicitHeight: implicitWidth

    // Same colours as the labels in the list, own colours included.
    readonly property color dotColor: syncState === "error" ? root.toneColor("overdue", Kirigami.Theme)
                                    : syncState === "stale" ? root.toneColor("today", Kirigami.Theme)
                                    : syncState === "busy" ? Kirigami.Theme.highlightColor
                                    : root.toneColor("progress", Kirigami.Theme)

    Canvas {
        id: ring
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const r = Math.min(width, height) / 2 - 1.5
            const cx = width / 2
            const cy = height / 2
            ctx.lineWidth = 1.5
            ctx.strokeStyle = Qt.alpha(Kirigami.Theme.textColor, 0.15)
            ctx.beginPath()
            ctx.arc(cx, cy, r, 0, Math.PI * 2)
            ctx.stroke()
            if (indicator.syncState === "ok" && indicator.progress > 0) {
                ctx.strokeStyle = Qt.alpha(Kirigami.Theme.textColor, 0.45)
                ctx.beginPath()
                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(1, indicator.progress))
                ctx.stroke()
            }
        }
        Connections {
            target: indicator
            function onProgressChanged() { ring.requestPaint() }
            function onSyncStateChanged() { ring.requestPaint() }
        }
    }

    Rectangle {
        id: dot
        anchors.centerIn: parent
        width: Math.round(parent.width * 0.45)
        height: width
        radius: width / 2
        color: indicator.dotColor

        SequentialAnimation on opacity {
            running: indicator.syncState === "busy"
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { from: 1; to: 0.3; duration: 500; easing.type: Easing.InOutQuad }
            NumberAnimation { from: 0.3; to: 1; duration: 500; easing.type: Easing.InOutQuad }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -Kirigami.Units.smallSpacing
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: indicator.clicked()
    }

    QQC2.ToolTip.text: tooltip
    QQC2.ToolTip.visible: mouse.containsMouse && tooltip !== ""
    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

    Accessible.role: Accessible.Button
    Accessible.name: tooltip
}
