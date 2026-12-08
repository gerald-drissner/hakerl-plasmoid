// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.iconthemes as KIconThemes

KCM.SimpleKCM {
    id: page

    property string cfg_icon: "view-calendar-tasks"
    property string cfg_badgeMode: "due"
    property alias cfg_hideBadgeWhenZero: zeroBox.checked
    property alias cfg_tooltipList: tooltipBox.checked

    KIconThemes.IconDialog {
        id: iconDialog
        onIconNameChanged: {
            if (iconDialog.iconName) {
                page.cfg_icon = iconDialog.iconName
            }
        }
    }

    Kirigami.FormLayout {

        RowLayout {
            Kirigami.FormData.label: i18n("Icon:")
            QQC2.Button {
                id: iconButton
                implicitWidth: Kirigami.Units.iconSizes.large + Kirigami.Units.largeSpacing * 2
                implicitHeight: implicitWidth
                onClicked: iconDialog.open()
                Accessible.name: i18n("Choose icon")
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.large
                    height: width
                    source: page.cfg_icon || "view-calendar-tasks"
                }
            }
            QQC2.Button {
                text: i18n("Default")
                icon.name: "edit-undo"
                enabled: page.cfg_icon !== "view-calendar-tasks"
                onClicked: page.cfg_icon = "view-calendar-tasks"
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Number on the icon:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Overdue and due today"), value: "due" },
                { text: i18n("Overdue only"), value: "overdue" },
                { text: i18n("All open tasks"), value: "open" },
                { text: i18n("No number"), value: "none" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_badgeMode))
            onActivated: page.cfg_badgeMode = currentValue
        }

        QQC2.CheckBox {
            id: zeroBox
            text: i18n("Hide the number when it is zero")
            enabled: page.cfg_badgeMode !== "none"
        }

        QQC2.CheckBox {
            id: tooltipBox
            Kirigami.FormData.label: i18n("Tooltip:")
            text: i18n("List overdue and today's tasks")
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("The number turns red as soon as a task is overdue. A middle click on the icon refreshes the list.")
        }
    }
}
