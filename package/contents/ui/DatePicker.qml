// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Small date picker with an optional time.

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

QQC2.Popup {
    id: picker

    // in: ISO date "YYYY-MM-DD" (or "") and "HH:MM" (or "")
    property string initialDate: ""
    property string initialTime: ""
    property bool allowTime: true
    property bool allowClear: true

    property string selectedDate: ""
    property int shownMonth: 0
    property int shownYear: 2026

    signal picked(var due)
    signal cleared()

    modal: true
    focus: true
    padding: Kirigami.Units.smallSpacing * 2
    // Stays inside its window: a narrow panel popup or a widget at the screen
    // edge. Where the window is narrow, the side buttons keep only their
    // symbols and the time field moves below its label.
    margins: Kirigami.Units.smallSpacing
    readonly property real room: parent && parent.Window.window ? parent.Window.width - 2 * margins
                                                                : Number.POSITIVE_INFINITY
    readonly property bool narrow: room < Kirigami.Units.gridUnit * 18
    width: Math.min(implicitWidth, room)
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

    function iso(d) {
        const m = d.getMonth() + 1
        const day = d.getDate()
        return d.getFullYear() + "-" + (m < 10 ? "0" : "") + m + "-" + (day < 10 ? "0" : "") + day
    }

    function openFor(dateIso, time) {
        initialDate = dateIso || ""
        initialTime = time || ""
        const base = initialDate ? new Date(Number(initialDate.substr(0, 4)), Number(initialDate.substr(5, 2)) - 1,
                                            Number(initialDate.substr(8, 2)))
                                 : new Date()
        selectedDate = initialDate || iso(new Date())
        shownMonth = base.getMonth()
        shownYear = base.getFullYear()
        timeField.text = initialTime
        open()
    }

    function moveMonth(delta) {
        let m = shownMonth + delta
        let y = shownYear
        while (m < 0) { m += 12; y -= 1 }
        while (m > 11) { m -= 12; y += 1 }
        shownMonth = m
        shownYear = y
    }

    function accept() {
        if (!timeField.acceptableInput && timeField.text !== "") {
            return
        }
        picked({ date: selectedDate, time: allowTime ? timeField.text : "" })
        close()
    }

    background: Rectangle {
        color: Kirigami.Theme.backgroundColor
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
        radius: Kirigami.Units.cornerRadius
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents3.ToolButton {
                icon.name: "go-previous"
                onClicked: picker.moveMonth(-1)
                Accessible.name: i18n("Previous month")
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.bold: true
                text: Qt.locale().standaloneMonthName(picker.shownMonth) + " " + picker.shownYear
            }
            PlasmaComponents3.ToolButton {
                icon.name: "go-next"
                onClicked: picker.moveMonth(1)
                Accessible.name: i18n("Next month")
            }
        }

        QQC2.DayOfWeekRow {
            Layout.fillWidth: true
            locale: Qt.locale()
            delegate: PlasmaComponents3.Label {
                required property string shortName
                text: shortName
                horizontalAlignment: Text.AlignHCenter
                opacity: 0.7
            }
        }

        QQC2.MonthGrid {
            id: grid
            Layout.fillWidth: true
            Layout.preferredWidth: Math.min(Kirigami.Units.gridUnit * 14,
                                            picker.room - picker.leftPadding - picker.rightPadding)
            month: picker.shownMonth
            year: picker.shownYear
            locale: Qt.locale()
            delegate: Rectangle {
                required property var model
                readonly property string dayIso: picker.iso(model.date)
                readonly property bool isSelected: dayIso === picker.selectedDate
                implicitWidth: Kirigami.Units.gridUnit * 2
                implicitHeight: Kirigami.Units.gridUnit * 1.6
                radius: Kirigami.Units.cornerRadius
                color: isSelected ? Kirigami.Theme.highlightColor
                     : (dayMouse.containsMouse ? Qt.alpha(Kirigami.Theme.highlightColor, 0.25) : "transparent")
                border.width: model.today ? 1 : 0
                border.color: Kirigami.Theme.highlightColor
                opacity: model.month === picker.shownMonth ? 1 : 0.45
                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    text: model.day
                    color: parent.isSelected ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                }
                MouseArea {
                    id: dayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: picker.selectedDate = parent.dayIso
                    onDoubleClicked: {
                        picker.selectedDate = parent.dayIso
                        picker.accept()
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            visible: picker.allowTime
            columns: picker.narrow ? 1 : 2
            PlasmaComponents3.Label {
                Layout.fillWidth: picker.narrow
                wrapMode: Text.Wrap
                text: i18n("Time (optional):")
            }
            PlasmaComponents3.TextField {
                id: timeField
                Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                placeholderText: i18nc("time placeholder", "hh:mm")
                inputMethodHints: Qt.ImhTime
                validator: RegularExpressionValidator {
                    regularExpression: /^(([01]?\d|2[0-3]):[0-5]\d)?$/
                }
                onAccepted: picker.accept()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents3.Button {
                visible: picker.allowClear
                text: i18n("No date")
                icon.name: "edit-clear"
                display: picker.narrow ? QQC2.AbstractButton.IconOnly : QQC2.AbstractButton.TextBesideIcon
                QQC2.ToolTip.text: text
                QQC2.ToolTip.visible: picker.narrow && hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: text
                onClicked: {
                    picker.cleared()
                    picker.close()
                }
            }
            Item { Layout.fillWidth: true }
            PlasmaComponents3.Button {
                text: i18n("Cancel")
                icon.name: "dialog-cancel"
                display: picker.narrow ? QQC2.AbstractButton.IconOnly : QQC2.AbstractButton.TextOnly
                QQC2.ToolTip.text: text
                QQC2.ToolTip.visible: picker.narrow && hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: text
                onClicked: picker.close()
            }
            PlasmaComponents3.Button {
                text: i18n("OK")
                icon.name: "dialog-ok"
                enabled: timeField.acceptableInput || timeField.text === ""
                onClicked: picker.accept()
            }
        }
    }
}
