// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

// Field and buttons side by side; when the widget is so narrow that the field
// would get less than about seven characters' room, the buttons move below it.
GridLayout {
    id: bar
    columns: narrow ? 1 : 2
    rowSpacing: Kirigami.Units.smallSpacing
    columnSpacing: Kirigami.Units.smallSpacing

    readonly property bool narrow: width > 0
        && width - buttons.implicitWidth - columnSpacing < Kirigami.Units.gridUnit * 7

    property var due: defaultDue()
    property int priority: 0
    property string targetList: ""
    readonly property string effectiveList: {
        if (targetList && root.writableLists.some(l => l.href === targetList)) {
            return targetList
        }
        return root.addTarget
    }
    readonly property var effectiveListInfo: root.writableLists.find(l => l.href === effectiveList) || null

    function defaultDue() {
        const kind = String(root.cfg.newTaskDue)
        return kind === "none" ? null : root.quickDue(kind)
    }

    function submit() {
        const text = input.text.trim()
        if (!text || !effectiveList) {
            return
        }
        root.addTask(text, due, priority, "", effectiveList)
        input.text = ""
        due = defaultDue()
        priority = 0
        input.forceActiveFocus()
    }

    function focusInput() {
        input.forceActiveFocus()
    }

    PlasmaComponents3.TextField {
        id: input
        Layout.fillWidth: true
        placeholderText: bar.effectiveList ? i18n("New task…") : i18n("No writable list")
        enabled: bar.effectiveList !== ""
        onAccepted: bar.submit()
        Keys.onEscapePressed: event => {
            if (text !== "") {
                text = ""
                event.accepted = true
            } else {
                event.accepted = false
            }
        }
    }

    RowLayout {
        id: buttons
        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.ToolButton {
            id: dueButton
            icon.name: "view-calendar-day"
            text: bar.due ? root.dueLabel(bar.due.date, bar.due.time, false) : ""
            display: bar.due ? QQC2.AbstractButton.TextBesideIcon : QQC2.AbstractButton.IconOnly
            enabled: input.enabled
            onClicked: dueMenu.popup(dueButton, 0, dueButton.height)
            QQC2.ToolTip.text: i18n("Due date")
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            Accessible.name: i18n("Due date")
        }

        PlasmaComponents3.ToolButton {
            id: prioButton
            visible: root.cfg.showPriority
            icon.name: "flag"
            icon.color: bar.priority > 0 ? root.toneColor(root.priorityKey(bar.priority), Kirigami.Theme) : Kirigami.Theme.textColor
            enabled: input.enabled
            onClicked: prioMenu.popup(prioButton, 0, prioButton.height)
            QQC2.ToolTip.text: i18n("Priority")
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            Accessible.name: i18n("Priority")
        }

        PlasmaComponents3.ToolButton {
            id: listButton
            visible: root.writableLists.length > 1
            icon.name: "view-list-details"
            enabled: input.enabled
            onClicked: listMenu.popup(listButton, 0, listButton.height)
            QQC2.ToolTip.text: bar.effectiveListInfo ? i18n("List: %1", bar.effectiveListInfo.name) : i18n("List")
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            Accessible.name: i18n("List")

            Rectangle {
                visible: bar.effectiveListInfo && bar.effectiveListInfo.color !== ""
                width: Kirigami.Units.smallSpacing * 2
                height: width
                radius: width / 2
                color: bar.effectiveListInfo ? (bar.effectiveListInfo.color || "transparent") : "transparent"
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Kirigami.Units.smallSpacing
            }
        }

        PlasmaComponents3.ToolButton {
            icon.name: "list-add"
            enabled: input.enabled && input.text.trim() !== ""
            onClicked: bar.submit()
            QQC2.ToolTip.text: i18n("Add task")
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            Accessible.name: i18n("Add task")
        }
    }

    PlasmaComponents3.Menu {
        id: dueMenu
        PlasmaComponents3.MenuItem {
            text: i18n("Today")
            icon.name: "go-jump-today"
            onTriggered: bar.due = root.quickDue("today")
        }
        PlasmaComponents3.MenuItem {
            text: i18n("Tomorrow")
            onTriggered: bar.due = root.quickDue("tomorrow")
        }
        PlasmaComponents3.MenuItem {
            text: i18n("This weekend")
            onTriggered: bar.due = root.quickDue("weekend")
        }
        PlasmaComponents3.MenuItem {
            text: i18n("Next week")
            onTriggered: bar.due = root.quickDue("nextweek")
        }
        PlasmaComponents3.MenuItem {
            text: i18n("Pick a date…")
            icon.name: "view-calendar"
            onTriggered: picker.openFor(bar.due ? bar.due.date : "", bar.due ? bar.due.time : "")
        }
        PlasmaComponents3.MenuSeparator {}
        PlasmaComponents3.MenuItem {
            text: i18n("No date")
            icon.name: "edit-clear"
            enabled: bar.due !== null
            onTriggered: bar.due = null
        }
    }

    PlasmaComponents3.Menu {
        id: prioMenu
        PlasmaComponents3.MenuItem {
            text: i18n("High")
            checkable: true
            checked: bar.priority === 1
            onTriggered: bar.priority = 1
        }
        PlasmaComponents3.MenuItem {
            text: i18n("Medium")
            checkable: true
            checked: bar.priority === 5
            onTriggered: bar.priority = 5
        }
        PlasmaComponents3.MenuItem {
            text: i18n("Low")
            checkable: true
            checked: bar.priority === 9
            onTriggered: bar.priority = 9
        }
        PlasmaComponents3.MenuItem {
            text: i18n("None")
            checkable: true
            checked: bar.priority === 0
            onTriggered: bar.priority = 0
        }
    }

    PlasmaComponents3.Menu {
        id: listMenu
        Instantiator {
            model: root.writableLists
            delegate: PlasmaComponents3.MenuItem {
                required property var modelData
                text: modelData.name
                checkable: true
                checked: modelData.href === bar.effectiveList
                onTriggered: bar.targetList = modelData.href
            }
            onObjectAdded: (index, object) => listMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => listMenu.removeItem(object)
        }
    }

    DatePicker {
        id: picker
        x: Math.round((bar.width - width) / 2)
        y: bar.height
        allowClear: true
        onPicked: d => bar.due = d
        onCleared: bar.due = null
    }

    Connections {
        target: root.cfg
        function onValueChanged(key, value) {
            if (key === "newTaskDue" && input.text === "") {
                bar.due = bar.defaultDue()
            }
        }
    }
}
