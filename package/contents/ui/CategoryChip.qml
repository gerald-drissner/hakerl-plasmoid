// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// One category under a task, note or journal entry. Style "chips": a small
// rounded label in the highlight colour of the theme, like in Hakerl Web.
// Style "text": quiet italic text, separated by commas. With the search
// switched on, a click searches for the category.

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

Item {
    id: chip

    required property string modelData
    required property int index
    property int count: 1
    property string style: "chips"
    property real fontFactor: 1
    // Strength of the tinted background, 0 to 0.4 (Settings → Display → Tint).
    property real tintAlpha: 0.14
    property bool clickable: false

    signal picked(string name)

    readonly property bool asChip: style !== "text"
    readonly property bool padded: asChip && tintAlpha > 0
    readonly property color tone: Kirigami.Theme.highlightColor
    readonly property bool lightBackground: Kirigami.Theme.backgroundColor.hslLightness > 0.5

    readonly property real padding: padded ? Kirigami.Units.smallSpacing * 2.5 : 0
    implicitWidth: label.implicitWidth + padding
    implicitHeight: label.implicitHeight + (padded ? 2 : 0)
    // A very long category never runs out of the row; it gets cut with “…”.
    width: parent ? Math.min(implicitWidth, parent.width) : implicitWidth
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        visible: chip.padded
        radius: height / 2
        // a bit stronger than the tint of due dates, as in Hakerl Web,
        // and stronger still under the mouse, so it reads as a button
        color: Qt.alpha(chip.tone, Math.min(0.6, chip.tintAlpha * (mouse.containsMouse && chip.clickable ? 2.6 : 1.5)))
    }

    PlasmaComponents3.Label {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, chip.width - chip.padding)
        elide: Text.ElideRight
        text: chip.modelData + (!chip.asChip && chip.index < chip.count - 1 ? "," : "")
        color: chip.asChip ? (chip.lightBackground ? Qt.darker(chip.tone, 1.35) : chip.tone)
             : mouse.containsMouse && chip.clickable ? Kirigami.Theme.linkColor
             : Kirigami.Theme.disabledTextColor
        font.pointSize: Kirigami.Theme.smallFont.pointSize * chip.fontFactor
        font.italic: !chip.asChip
        textFormat: Text.PlainText
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: chip.clickable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.picked(chip.modelData)
    }

    QQC2.ToolTip.text: i18n("Show everything with “%1”", chip.modelData)
    QQC2.ToolTip.visible: mouse.containsMouse && chip.clickable
    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
}
