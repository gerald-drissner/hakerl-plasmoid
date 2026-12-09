// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// One note or journal entry. Click opens it, right click shows the menu.

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

Item {
    id: row

    required property int index
    required property var model

    readonly property bool expanded: root.expandedHref === model.href
    readonly property bool editing: root.editingHref === model.href
    readonly property bool confirmingDelete: root.deleteHref === model.href
    readonly property real fontFactor: Math.max(0.7, root.cfg.fontScale / 100)
    readonly property int vpad: root.cfg.compactRows ? 1 : Kirigami.Units.smallSpacing
    // Little room below the title: the editor puts its labels above the
    // fields, Cancel shows only its symbol, buttons wrap if they must.
    readonly property bool narrow: width - Kirigami.Units.smallSpacing * 3 - kindIcon.width
                                   < Kirigami.Units.gridUnit * 13
    readonly property bool isJournal: model.kind === "journal"
    readonly property bool cancelled: model.status === "CANCELLED"
    readonly property var textLines: model.description.split("\n").filter(l => l.trim() !== "")
    // Without a title (common in jtx Board) the first line of the text stands in for it.
    readonly property string title: model.summary !== "" ? model.summary : (textLines.length > 0 ? textLines[0] : "")
    readonly property string preview: model.summary !== "" ? (textLines.length > 0 ? textLines[0] : "")
                                                           : (textLines.length > 1 ? textLines[1] : "")

    width: ListView.view ? ListView.view.width : implicitWidth
    implicitHeight: column.implicitHeight + vpad * 2

    Rectangle {
        anchors.fill: parent
        color: row.expanded ? Qt.alpha(Kirigami.Theme.textColor, 0.07)
             : hover.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.04) : "transparent"
        radius: Kirigami.Units.smallSpacing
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

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                id: kindIcon
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: 2
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                source: row.isJournal ? "view-pim-journal" : "view-pim-notes"
                opacity: 0.6
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: row.title
                    wrapMode: Text.Wrap
                    maximumLineCount: row.expanded ? 0 : 2
                    elide: Text.ElideRight
                    font.italic: row.cancelled
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * row.fontFactor
                    opacity: row.cancelled ? 0.45 : 1
                    textFormat: Text.PlainText
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing * 1.5
                    visible: timeLabel.visible || statusLabel.visible || recurIcon.visible || listInfo.visible || catLabel.visible

                    PlasmaComponents3.Label {
                        id: timeLabel
                        visible: row.isJournal && row.model.time !== ""
                        text: row.model.time
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.smallFont.pointSize * row.fontFactor
                    }

                    PlasmaComponents3.Label {
                        id: statusLabel
                        visible: row.model.status === "DRAFT" || row.cancelled
                        text: row.cancelled ? i18nc("journal status", "Cancelled") : i18nc("journal status", "Draft")
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.smallFont.pointSize * row.fontFactor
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
                        visible: root.cfg.showListName && row.model.listName !== "" && root.journalLists.length > 1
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
                    visible: root.cfg.showDescription && !row.expanded && row.preview !== ""
                    text: row.preview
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

        Loader {
            Layout.fillWidth: true
            Layout.leftMargin: kindIcon.width + Kirigami.Units.smallSpacing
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
                    text: i18n("Delete")
                    icon.name: "edit-delete"
                    onClicked: row.askDelete()
                }
            }
        }
    }

    Component {
        id: confirmComponent
        GridLayout {
            columns: row.narrow ? 1 : 2
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: row.isJournal ? i18n("Delete this journal entry for good?") : i18n("Delete this note for good?")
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
                        root.deleteEntry(row.model.href, row.model.etag)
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
            property var date: row.model.hasDate ? { date: row.model.date, time: row.model.time } : null

            function save() {
                const title = titleField.text.trim()
                const text = descField.text.trim()
                if (!title && !text) {
                    titleField.forceActiveFocus()
                    return
                }
                const fields = {}
                if (title !== row.model.summary) {
                    fields.summary = title
                }
                if (text !== row.model.description.trim()) {
                    fields.description = descField.text
                }
                if (row.isJournal && editor.date) {
                    const oldDate = row.model.date + " " + row.model.time
                    const newDate = editor.date.date + " " + (editor.date.time || "")
                    if (oldDate !== newDate) {
                        fields.date = editor.date
                    }
                }
                const cats = catField.text.split(",").map(c => c.trim()).filter(c => c !== "")
                if (cats.join(", ") !== row.model.categories) {
                    fields.categories = cats
                }
                const href = row.model.href
                root.finishEditing()
                if (Object.keys(fields).length > 0) {
                    root.updateEntry(href, fields)
                }
            }

            PlasmaComponents3.TextField {
                id: titleField
                Layout.fillWidth: true
                text: row.model.summary
                placeholderText: i18n("Title")
                onAccepted: editor.save()
                Keys.onEscapePressed: root.finishEditing()
                Component.onCompleted: forceActiveFocus()
            }
            QQC2.TextArea {
                id: descField
                Layout.fillWidth: true
                Layout.minimumHeight: Kirigami.Units.gridUnit * (row.isJournal ? 4 : 5)
                text: row.model.description
                placeholderText: i18n("Text")
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
            GridLayout {
                Layout.fillWidth: true
                columns: row.narrow ? 1 : 2
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.smallSpacing

                PlasmaComponents3.Label {
                    visible: row.isJournal
                    text: i18n("Date:")
                    Layout.alignment: (row.narrow ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
                    opacity: 0.8
                }
                RowLayout {
                    visible: row.isJournal
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.ToolButton {
                        icon.name: "view-calendar-day"
                        text: editor.date ? root.journalDayLabel(editor.date.date)
                                            + (editor.date.time ? ", " + editor.date.time : "")
                                          : i18n("No date")
                        onClicked: editPicker.openFor(editor.date ? editor.date.date : "", editor.date ? editor.date.time : "")
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                }

                PlasmaComponents3.Label {
                    text: i18n("Categories:")
                    Layout.alignment: (row.narrow ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
                    opacity: 0.8
                }
                PlasmaComponents3.TextField {
                    id: catField
                    Layout.fillWidth: true
                    text: row.model.categories
                    placeholderText: i18n("separated by commas")
                    onAccepted: editor.save()
                    Keys.onEscapePressed: root.finishEditing()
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
                allowClear: false
                onPicked: d => editor.date = d
            }
        }
    }

    function askDelete() {
        if (root.cfg.confirmDelete) {
            root.expandedHref = model.href
            root.deleteHref = model.href
        } else {
            root.deleteEntry(model.href, model.etag)
        }
    }

    // Built on right click and destroyed when it closes.
    function openContextMenu() {
        const menu = contextMenuComponent.createObject(row)
        if (menu) {
            menu.popup()
        }
    }

    Component {
        id: contextMenuComponent
        PlasmaComponents3.Menu {
            onClosed: destroy()
            PlasmaComponents3.MenuItem {
                text: i18n("Edit…")
                icon.name: "document-edit"
                onTriggered: {
                    root.expandedHref = row.model.href
                    root.editingHref = row.model.href
                }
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
