// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property string cfg_newTaskDue: "none"
    property string cfg_newTaskStatus: ""
    property alias cfg_advanceRecurring: recurBox.checked
    property alias cfg_confirmDelete: confirmBox.checked
    property alias cfg_settleSeconds: settleSpin.value
    property alias cfg_refreshOnOpen: openBox.checked
    property alias cfg_notifyAtDueTime: dueNotifyBox.checked
    property alias cfg_notifyDailySummary: summaryBox.checked
    property alias cfg_dailySummaryHour: hourSpin.value

    Kirigami.FormLayout {

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("New tasks are due:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("No date"), value: "none" },
                { text: i18n("Today"), value: "today" },
                { text: i18n("Tomorrow"), value: "tomorrow" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_newTaskDue))
            onActivated: page.cfg_newTaskDue = currentValue
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Status of new tasks:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18nc("task status", "No status"), value: "" },
                { text: i18nc("task status", "Needs action"), value: "NEEDS-ACTION" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_newTaskStatus))
            onActivated: page.cfg_newTaskStatus = currentValue
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("Also used when you uncheck a completed task.")
        }

        QQC2.CheckBox {
            id: recurBox
            Kirigami.FormData.label: i18n("Recurring tasks:")
            text: i18n("Checking off moves them to the next date")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("Works for daily, weekly, monthly and yearly rules with an interval. Other rules are simply completed.")
        }

        QQC2.SpinBox {
            id: settleSpin
            Kirigami.FormData.label: i18n("Keep checked tasks visible for:")
            from: 0
            to: 60
            textFromValue: (value, locale) => i18np("%1 second", "%1 seconds", value)
            valueFromText: (text, locale) => parseInt(text) || 0
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("Time to undo a click by mistake before the list is refreshed.")
        }

        QQC2.CheckBox {
            id: confirmBox
            Kirigami.FormData.label: i18n("Deleting:")
            text: i18n("Ask before deleting a task")
        }

        QQC2.CheckBox {
            id: openBox
            Kirigami.FormData.label: i18n("Refresh:")
            text: i18n("When the popup opens")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Notifications")
        }

        QQC2.CheckBox {
            id: dueNotifyBox
            text: i18n("When a task with a time becomes due")
        }
        RowLayout {
            QQC2.CheckBox {
                id: summaryBox
                text: i18n("Daily overview from")
            }
            QQC2.SpinBox {
                id: hourSpin
                from: 0
                to: 23
                enabled: summaryBox.checked
                textFromValue: (value, locale) => (value < 10 ? "0" : "") + value + ":00"
                valueFromText: (text, locale) => parseInt(text) || 8
            }
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("The overview appears once a day, at the first refresh after this hour, if something is due or overdue.")
        }
    }
}
