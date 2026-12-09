// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

Item {
    id: row

    // Small rounded label. With a tone it gets a faint tinted background,
    // without one it is plain grey text.
    component Chip: Rectangle {
        id: chip
        property alias text: chipLabel.text
        property string toneKey: ""
        readonly property color tone: root.toneColor(toneKey, Kirigami.Theme)
        property bool tinted: toneKey !== ""
        property bool strong: false
        readonly property bool padded: tinted && root.tintAlpha > 0
        implicitWidth: chipLabel.implicitWidth + (padded ? Kirigami.Units.smallSpacing * 2.5 : 0)
        implicitHeight: chipLabel.implicitHeight + (padded ? 2 : 0)
        radius: height / 2
        color: tinted && root.tintAlpha > 0 ? Qt.alpha(tone, root.tintAlpha) : "transparent"
        PlasmaComponents3.Label {
            id: chipLabel
            anchors.centerIn: parent
            // a bit darker on light backgrounds for contrast
            color: !chip.tinted ? Kirigami.Theme.disabledTextColor
                 : Kirigami.Theme.backgroundColor.hslLightness > 0.5 ? Qt.darker(chip.tone, 1.45) : chip.tone
            font.pointSize: Kirigami.Theme.smallFont.pointSize * row.fontFactor
            font.weight: chip.strong ? Font.DemiBold : Font.Normal
        }
    }

    required property int index
    required property var model

    readonly property bool expanded: root.expandedHref === model.href
    readonly property bool editing: root.editingHref === model.href
    readonly property bool confirmingDelete: root.deleteHref === model.href
    readonly property real fontFactor: Math.max(0.7, root.cfg.fontScale / 100)
    readonly property bool overdue: !model.done && model.section === "overdue"
    readonly property bool dueToday: !model.done && model.section === "today"
    readonly property int vpad: root.cfg.compactRows ? 1 : Kirigami.Units.smallSpacing
    // Subtasks step in by a grid unit per level (at most four), in a narrow
    // widget by half of that, so deep subtasks keep room for their text.
    readonly property real indent: Math.min(model.depth, 4)
        * (width < Kirigami.Units.gridUnit * 16 ? Kirigami.Units.gridUnit / 2 : Kirigami.Units.gridUnit)
    // Little room below the title: the editor puts its labels above the
    // fields, Cancel shows only its symbol, buttons wrap if they must.
    readonly property bool narrow: width - Kirigami.Units.smallSpacing * 3 - check.width - indent
                                   < Kirigami.Units.gridUnit * 13

    width: ListView.view ? ListView.view.width : implicitWidth
    implicitHeight: column.implicitHeight + vpad * 2

    Rectangle {
        anchors.fill: parent
        color: row.expanded ? Qt.alpha(Kirigami.Theme.textColor, 0.07)
             : hover.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.04) : "transparent"
        radius: Kirigami.Units.cornerRadius
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                row.openContextMenu()
            } else if (!row.editing) {
                root.expandedHref = row.expanded ? "" : row.model.href
            }
        }
    }

    ColumnLayout {
        id: column
        x: Kirigami.Units.smallSpacing
        y: row.vpad
        width: row.width - Kirigami.Units.smallSpacing * 2
        spacing: 0
        // While searching, a parent task that does not match itself is shown faint.
        opacity: row.model.onlyContext && !row.expanded ? 0.55 : 1

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Item {
                visible: row.model.depth > 0
                Layout.preferredWidth: row.indent
                Layout.preferredHeight: 1
            }

            Rectangle {
                visible: root.cfg.showPriority && row.model.priority > 0
                Layout.preferredWidth: 3
                Layout.fillHeight: true
                Layout.topMargin: 3
                Layout.bottomMargin: 3
                radius: 1.5
                color: root.toneColor(root.priorityKey(row.model.priority), Kirigami.Theme)
                opacity: row.model.done ? 0.3 : 0.6
            }

            PlasmaComponents3.CheckBox {
                id: check
                Layout.alignment: Qt.AlignTop
                checked: row.model.done
                enabled: !row.model.busy && !row.editing
                onToggled: root.setDone(row.model.href, checked)
                Accessible.name: row.model.done ? i18n("Mark as not done: %1", row.model.summary)
                                                : i18n("Mark as done: %1", row.model.summary)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: row.model.summary
                    wrapMode: Text.Wrap
                    maximumLineCount: row.expanded ? 0 : 3
                    elide: Text.ElideRight
                    font.strikeout: row.model.done
                    font.italic: row.model.status === "CANCELLED"
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * row.fontFactor
                    opacity: row.model.status === "CANCELLED" ? 0.45 : row.model.done ? 0.55 : 1
                    textFormat: Text.PlainText
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing * 1.5
                    visible: statusTag.visible || dueLabel.visible || recurIcon.visible || listInfo.visible || catLabel.visible

                    Chip {
                        id: statusTag
                        readonly property string mode: String(root.cfg.statusDisplay)
                        visible: mode === "always"
                                 || (mode === "special" && (row.model.status === "IN-PROCESS" || row.model.status === "CANCELLED"))
                        text: root.statusLabel(row.model.status)
                              + (row.model.status === "IN-PROCESS" && row.model.percent > 0 ? " · " + row.model.percent + " %" : "")
                        toneKey: row.model.status === "IN-PROCESS" && !row.model.done ? "progress" : ""
                    }

                    Chip {
                        id: dueLabel
                        visible: row.model.hasDue
                        text: root.dueLabel(row.model.dueDate, row.model.dueTime, row.model.done)
                        toneKey: root.dueTone(row.model.section, row.model.done)
                        strong: row.model.section === "overdue" && !row.model.done
                    }

                    Kirigami.Icon {
                        id: recurIcon
                        visible: row.model.recurring
                        source: "media-playlist-repeat"
                        width: Kirigami.Units.iconSizes.small * 0.8
                        height: width
                        opacity: 0.7
                    }

                    Row {
                        id: listInfo
                        visible: root.cfg.showListName && String(root.cfg.groupBy) !== "list"
                                 && row.model.listName !== "" && root.shownListCount > 1
                        spacing: Kirigami.Units.smallSpacing
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Kirigami.Units.smallSpacing * 1.6
                            height: width
                            radius: width / 2
                            color: row.model.listColor || Kirigami.Theme.disabledTextColor
                        }
                        PlasmaComponents3.Label {
                            text: row.model.listName
                            color: Kirigami.Theme.disabledTextColor
                            font.pointSize: Kirigami.Theme.smallFont.pointSize * row.fontFactor
                        }
                    }

                    // Each category on its own; a click searches for it.
                    Row {
                        id: catLabel
                        visible: root.cfg.showCategories && row.model.categories !== ""
                        Repeater {
                            id: catRepeater
                            model: root.categoryList(row.model.categories)
                            PlasmaComponents3.Label {
                                id: catName
                                required property string modelData
                                required property int index
                                text: modelData + (index < catRepeater.count - 1 ? ", " : "")
                                color: catMouse.containsMouse && root.cfg.showSearch ? Kirigami.Theme.linkColor
                                                                                     : Kirigami.Theme.disabledTextColor
                                font.pointSize: Kirigami.Theme.smallFont.pointSize * row.fontFactor
                                font.italic: true
                                MouseArea {
                                    id: catMouse
                                    anchors.fill: parent
                                    enabled: root.cfg.showSearch
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.addSearchCategory(catName.modelData)
                                }
                                QQC2.ToolTip.text: i18n("Show everything with “%1”", catName.modelData)
                                QQC2.ToolTip.visible: catMouse.containsMouse
                                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                            }
                        }
                    }
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    visible: root.cfg.showDescription && !row.expanded && row.model.description !== ""
                    text: row.model.description.split("\n")[0]
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    color: Kirigami.Theme.disabledTextColor
                    font.pointSize: Kirigami.Theme.smallFont.pointSize * row.fontFactor
                    textFormat: Text.PlainText
                }
            }

            PlasmaComponents3.BusyIndicator {
                visible: row.model.busy
                running: visible
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.alignment: Qt.AlignTop
            }
        }

        // ----------------------------------------------------------- details
        Loader {
            Layout.fillWidth: true
            Layout.leftMargin: check.width + Kirigami.Units.smallSpacing + row.indent
            active: row.expanded
            visible: active
            sourceComponent: row.editing ? editComponent : (row.confirmingDelete ? confirmComponent : detailsComponent)
        }
    }

    Component {
        id: detailsComponent
        ColumnLayout {
            spacing: Kirigami.Units.smallSpacing
            QQC2.TextArea {
                Layout.fillWidth: true
                visible: row.model.description !== ""
                text: row.model.description
                readOnly: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                selectByMouse: true
                background: null
                padding: 0
                color: Kirigami.Theme.textColor
                font.pointSize: Kirigami.Theme.smallFont.pointSize * row.fontFactor
            }
            Flow {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                PlasmaComponents3.ToolButton {
                    text: i18n("Edit")
                    icon.name: "document-edit"
                    onClicked: root.editingHref = row.model.href
                }
                PlasmaComponents3.ToolButton {
                    text: i18n("Subtask")
                    icon.name: "list-add"
                    visible: row.model.uid !== ""
                    onClicked: {
                        subField.visible = true
                        subField.forceActiveFocus()
                    }
                }
                PlasmaComponents3.ToolButton {
                    text: i18n("Delete")
                    icon.name: "edit-delete"
                    onClicked: row.askDelete()
                }
            }
            PlasmaComponents3.TextField {
                id: subField
                Layout.fillWidth: true
                visible: false
                placeholderText: i18n("New subtask…")
                onAccepted: {
                    if (text.trim() !== "") {
                        root.addTask(text.trim(), null, 0, row.model.uid, row.model.listHref)
                        text = ""
                        visible = false
                    }
                }
                Keys.onEscapePressed: visible = false
            }
        }
    }

    Component {
        id: confirmComponent
        GridLayout {
            columns: row.narrow ? 1 : 2
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: i18n("Delete this task for good?")
                wrapMode: Text.Wrap
            }
            // right to left: Cancel at the right edge, Delete beside it
            Flow {
                Layout.fillWidth: row.narrow
                Layout.preferredWidth: confirmCancel.implicitWidth + spacing + confirmDelete.implicitWidth
                layoutDirection: Qt.RightToLeft
                spacing: Kirigami.Units.smallSpacing
                PlasmaComponents3.Button {
                    id: confirmCancel
                    text: i18n("Cancel")
                    icon.name: "dialog-cancel"
                    display: row.narrow ? QQC2.AbstractButton.IconOnly : QQC2.AbstractButton.TextOnly
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: row.narrow && hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    Accessible.name: text
                    onClicked: root.deleteHref = ""
                }
                PlasmaComponents3.Button {
                    id: confirmDelete
                    text: i18n("Delete")
                    icon.name: "edit-delete"
                    onClicked: {
                        root.deleteHref = ""
                        root.deleteTask(row.model.href, row.model.etag)
                    }
                }
            }
        }
    }

    Component {
        id: editComponent
        ColumnLayout {
            id: editor
            spacing: Kirigami.Units.smallSpacing
            property var due: row.model.hasDue ? { date: row.model.dueDate, time: row.model.dueTime } : null
            property int priority: row.model.priority
            property string status: row.model.status

            function save() {
                const title = titleField.text.trim()
                if (!title) {
                    titleField.forceActiveFocus()
                    return
                }
                const fields = {}
                if (title !== row.model.summary) {
                    fields.summary = title
                }
                if (descField.text.trim() !== row.model.description.trim()) {
                    fields.description = descField.text
                }
                const oldDue = row.model.hasDue ? row.model.dueDate + " " + row.model.dueTime : ""
                const newDue = due ? due.date + " " + (due.time || "") : ""
                if (oldDue !== newDue) {
                    fields.due = due
                }
                if (priority !== row.model.priority) {
                    fields.priority = priority
                }
                if (status !== row.model.status) {
                    fields.status = status
                }
                const href = row.model.href
                root.finishEditing()
                if (Object.keys(fields).length > 0) {
                    root.updateTask(href, fields)
                }
            }

            PlasmaComponents3.TextField {
                id: titleField
                Layout.fillWidth: true
                text: row.model.summary
                onAccepted: editor.save()
                Keys.onEscapePressed: root.finishEditing()
                Component.onCompleted: forceActiveFocus()
            }
            QQC2.TextArea {
                id: descField
                Layout.fillWidth: true
                Layout.minimumHeight: Kirigami.Units.gridUnit * 3
                text: row.model.description
                placeholderText: i18n("Description")
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
            GridLayout {
                Layout.fillWidth: true
                columns: row.narrow ? 1 : 2
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    text: i18n("Due:")
                    Layout.alignment: (row.narrow ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
                    opacity: 0.8
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.ToolButton {
                        icon.name: "view-calendar-day"
                        text: editor.due ? root.dueLabel(editor.due.date, editor.due.time, false) : i18n("No date")
                        onClicked: editPicker.openFor(editor.due ? editor.due.date : "", editor.due ? editor.due.time : "")
                    }
                    PlasmaComponents3.ToolButton {
                        visible: editor.due !== null
                        icon.name: "edit-clear"
                        onClicked: editor.due = null
                        QQC2.ToolTip.text: i18n("No date")
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                        Accessible.name: i18n("No date")
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                }

                PlasmaComponents3.Label {
                    text: i18n("Status:")
                    Layout.alignment: (row.narrow ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
                    opacity: 0.8
                }
                PlasmaComponents3.ComboBox {
                    Layout.fillWidth: true
                    readonly property var values: ["", "NEEDS-ACTION", "IN-PROCESS", "COMPLETED", "CANCELLED"]
                    model: values.map(v => root.statusLabel(v))
                    currentIndex: Math.max(0, values.indexOf(editor.status))
                    onActivated: index => editor.status = values[index]
                }

                PlasmaComponents3.Label {
                    text: i18n("Priority:")
                    Layout.alignment: (row.narrow ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
                    opacity: 0.8
                }
                PlasmaComponents3.ComboBox {
                    Layout.fillWidth: true
                    model: [i18n("No priority"), i18n("High"), i18n("Medium"), i18n("Low")]
                    currentIndex: editor.priority === 0 ? 0 : editor.priority <= 4 ? 1 : editor.priority === 5 ? 2 : 3
                    onActivated: index => editor.priority = [0, 1, 5, 9][index]
                }
            }
            // right to left: Save at the right edge, Cancel beside it
            Flow {
                Layout.fillWidth: true
                layoutDirection: Qt.RightToLeft
                spacing: Kirigami.Units.smallSpacing
                PlasmaComponents3.Button {
                    text: i18n("Save")
                    icon.name: "document-save"
                    onClicked: editor.save()
                }
                PlasmaComponents3.Button {
                    text: i18n("Cancel")
                    icon.name: "dialog-cancel"
                    display: row.narrow ? QQC2.AbstractButton.IconOnly : QQC2.AbstractButton.TextOnly
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: row.narrow && hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    Accessible.name: text
                    onClicked: root.finishEditing()
                }
            }
            DatePicker {
                id: editPicker
                x: Math.round((editor.width - width) / 2)
                y: 0
                onPicked: d => editor.due = d
                onCleared: editor.due = null
            }
        }
    }

    function askDelete() {
        if (root.cfg.confirmDelete) {
            root.expandedHref = model.href
            root.deleteHref = model.href
        } else {
            root.deleteTask(model.href, model.etag)
        }
    }

    // The context menu is built on right click and destroyed when it closes,
    // so a long list does not keep a full menu with submenus for every row.
    function openContextMenu() {
        const menu = contextMenuComponent.createObject(row)
        if (menu) {
            menu.popup()
        }
    }

    Component {
        id: contextMenuComponent
        PlasmaComponents3.Menu {
            id: contextMenu
            // Plasma's own delegate for submenu entries reads parent.width
            // before the entry has a parent and logs a TypeError each time.
            delegate: PlasmaComponents3.MenuItem {
                width: parent ? parent.width : implicitWidth
            }
            onClosed: destroy()
            PlasmaComponents3.MenuItem {
                text: row.model.done ? i18n("Mark as not done") : i18n("Mark as done")
                icon.name: row.model.done ? "edit-undo" : "checkmark"
                onTriggered: root.setDone(row.model.href, !row.model.done)
            }
            PlasmaComponents3.MenuItem {
                text: i18n("Edit…")
                icon.name: "document-edit"
                onTriggered: {
                    root.expandedHref = row.model.href
                    root.editingHref = row.model.href
                }
            }
            PlasmaComponents3.Menu {
                title: i18n("Due")
                PlasmaComponents3.MenuItem {
                    text: i18n("Today")
                    onTriggered: root.updateTask(row.model.href, { due: root.quickDue("today") })
                }
                PlasmaComponents3.MenuItem {
                    text: i18n("Tomorrow")
                    onTriggered: root.updateTask(row.model.href, { due: root.quickDue("tomorrow") })
                }
                PlasmaComponents3.MenuItem {
                    text: i18n("This weekend")
                    onTriggered: root.updateTask(row.model.href, { due: root.quickDue("weekend") })
                }
                PlasmaComponents3.MenuItem {
                    text: i18n("Next week")
                    onTriggered: root.updateTask(row.model.href, { due: root.quickDue("nextweek") })
                }
                PlasmaComponents3.MenuSeparator {}
                PlasmaComponents3.MenuItem {
                    text: i18n("No date")
                    enabled: row.model.hasDue
                    onTriggered: root.updateTask(row.model.href, { due: null })
                }
            }
            PlasmaComponents3.Menu {
                id: statusMenu
                title: i18n("Status")
                Instantiator {
                    model: ["", "NEEDS-ACTION", "IN-PROCESS", "COMPLETED", "CANCELLED"]
                    delegate: PlasmaComponents3.MenuItem {
                        required property string modelData
                        text: root.statusLabel(modelData)
                        checkable: true
                        checked: row.model.status === modelData
                        onTriggered: root.setStatus(row.model.href, modelData)
                    }
                    onObjectAdded: (index, object) => statusMenu.insertItem(index, object)
                    onObjectRemoved: (index, object) => statusMenu.removeItem(object)
                }
            }
            PlasmaComponents3.Menu {
                title: i18n("Priority")
                PlasmaComponents3.MenuItem {
                    text: i18n("High")
                    onTriggered: root.updateTask(row.model.href, { priority: 1 })
                }
                PlasmaComponents3.MenuItem {
                    text: i18n("Medium")
                    onTriggered: root.updateTask(row.model.href, { priority: 5 })
                }
                PlasmaComponents3.MenuItem {
                    text: i18n("Low")
                    onTriggered: root.updateTask(row.model.href, { priority: 9 })
                }
                PlasmaComponents3.MenuItem {
                    text: i18n("None")
                    onTriggered: root.updateTask(row.model.href, { priority: 0 })
                }
            }
            PlasmaComponents3.MenuItem {
                text: i18n("Add subtask…")
                icon.name: "list-add"
                visible: row.model.uid !== ""
                onTriggered: root.expandedHref = row.model.href
            }
            PlasmaComponents3.MenuSeparator {}
            PlasmaComponents3.MenuItem {
                text: i18n("Delete…")
                icon.name: "edit-delete"
                onTriggered: row.askDelete()
            }
        }
    }
}
