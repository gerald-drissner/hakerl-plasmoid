// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// One category under a task, note or journal entry. Style "chips": a small
// rounded label in the highlight colour of the theme, like in Hakerl Web.
// Style "text": quiet italic text, separated by commas. With the search
// switched on, a click searches for the category.
//
// The colour comes from the list (an own colour, one from the name of the
// category, or the accent of the theme). Colors.js only shifts how light
// the text is drawn, so it stays readable with a dark or light theme and
// with a pale or a very strong colour.

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import "Colors.js" as Colors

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
    readonly property bool hot: mouse.containsMouse && clickable
    // set by the list: own colour, colour from the name, or the accent
    property color tone: Kirigami.Theme.highlightColor
    // The accent laid over the background as one solid colour: the label
    // looks the same in a popup, on the desktop and over a wallpaper, and
    // the text colour can be checked against exactly this colour.
    readonly property color fill: Colors.mix(Kirigami.Theme.backgroundColor, tone,
                                             Math.min(0.6, tintAlpha * (hot ? 2.6 : 1.5)))
    readonly property color ink: Colors.readable(tone, padded ? fill : Kirigami.Theme.backgroundColor)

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
        color: chip.fill
    }

    PlasmaComponents3.Label {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, chip.width - chip.padding)
        elide: Text.ElideRight
        text: chip.modelData + (!chip.asChip && chip.index < chip.count - 1 ? "," : "")
        color: chip.asChip ? chip.ink
             : chip.hot ? Kirigami.Theme.linkColor
             : Kirigami.Theme.disabledTextColor
        font.pointSize: Kirigami.Theme.smallFont.pointSize * chip.fontFactor
        font.italic: !chip.asChip
        font.weight: chip.asChip ? Font.Medium : Font.Normal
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
