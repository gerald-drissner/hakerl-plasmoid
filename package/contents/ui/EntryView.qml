// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Notes or journal entries: a field for a new one, the list, a hint when empty.

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: view

    property string kind: "notes" // "notes" or "journal"
    readonly property bool isJournal: kind === "journal"
    readonly property real listContentHeight: entryList.contentHeight
    readonly property bool emptyVisible: empty.visible
    readonly property real emptyHeight: empty.implicitHeight

    property string targetList: ""
    readonly property string effectiveList: {
        if (targetList && root.writableJournalLists.some(l => l.href === targetList)) {
            return targetList
        }
        return root.entryTarget
    }
    readonly property var effectiveListInfo: root.writableJournalLists.find(l => l.href === effectiveList) || null
    // journal only: { date, time } for the next entry, null = today
    property var entryDate: null

    spacing: Kirigami.Units.smallSpacing

    function submit() {
        const text = input.text.trim()
        if (!text || !effectiveList) {
            return
        }
        root.addEntry(isJournal ? "journal" : "note", text, "", isJournal ? entryDate : null, effectiveList)
        input.text = ""
        entryDate = null
        input.forceActiveFocus()
    }

    function focusInput() {
        input.forceActiveFocus()
    }

    function focusList() {
        entryList.forceActiveFocus()
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        type: Kirigami.MessageType.Information
        visible: root.loadedOnce && root.journalLists.length === 0
        text: i18n("This account has no list for notes and journal entries yet. In Baïkal, tick “Notes” for a calendar. DAVx⁵ and jtx Board can create such a list too. If you do not need notes or journal, switch them off under Settings → Content.")
    }

    // Same as the task field: the buttons move below the field when it gets too narrow.
    GridLayout {
        id: addRow
        Layout.fillWidth: true
        columns: narrow ? 1 : 2
        rowSpacing: Kirigami.Units.smallSpacing
        columnSpacing: Kirigami.Units.smallSpacing
        visible: root.cfg.showAddField && root.loadedOnce && root.journalLists.length > 0

        readonly property bool narrow: width > 0
            && width - addButtons.implicitWidth - columnSpacing < Kirigami.Units.gridUnit * 7

        PlasmaComponents3.TextField {
            id: input
            Layout.fillWidth: true
            placeholderText: {
                if (!view.effectiveList) {
                    return i18n("No writable list")
                }
                if (!view.isJournal) {
                    return i18n("New note…")
                }
                return view.entryDate ? i18n("New journal entry for %1…", root.journalDayLabel(view.entryDate.date))
                                      : i18n("New journal entry for today…")
            }
            enabled: view.effectiveList !== ""
            onAccepted: view.submit()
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
            id: addButtons
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.ToolButton {
                id: dateButton
                visible: view.isJournal
                icon.name: "view-calendar-day"
                text: view.entryDate ? root.journalDayLabel(view.entryDate.date) : ""
                display: view.entryDate ? QQC2.AbstractButton.TextBesideIcon : QQC2.AbstractButton.IconOnly
                enabled: input.enabled
                onClicked: picker.openFor(view.entryDate ? view.entryDate.date : "", view.entryDate ? view.entryDate.time : "")
                QQC2.ToolTip.text: i18n("Date")
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: i18n("Date")
            }

            PlasmaComponents3.ToolButton {
                id: listButton
                visible: root.writableJournalLists.length > 1
                icon.name: "view-list-details"
                enabled: input.enabled
                onClicked: listMenu.popup(listButton, 0, listButton.height)
                QQC2.ToolTip.text: view.effectiveListInfo ? i18n("List: %1", view.effectiveListInfo.name) : i18n("List")
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: i18n("List")

                Rectangle {
                    visible: view.effectiveListInfo && view.effectiveListInfo.color !== ""
                    width: Kirigami.Units.smallSpacing * 2
                    height: width
                    radius: width / 2
                    color: view.effectiveListInfo ? (view.effectiveListInfo.color || "transparent") : "transparent"
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Kirigami.Units.smallSpacing
                }
            }

            PlasmaComponents3.ToolButton {
                icon.name: "list-add"
                enabled: input.enabled && input.text.trim() !== ""
                onClicked: view.submit()
                QQC2.ToolTip.text: view.isJournal ? i18n("Add journal entry") : i18n("Add note")
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: view.isJournal ? i18n("Add journal entry") : i18n("Add note")
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: empty.visible ? empty.implicitHeight + Kirigami.Units.largeSpacing * 2 : 0

        PlasmaComponents3.ScrollView {
            id: entryScroll
            anchors.fill: parent
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
            contentWidth: availableWidth

            ListView {
                id: entryList
                model: view.isJournal ? root.journalEntriesModel : root.notesModel
                clip: true
                spacing: root.cfg.compactRows ? 0 : 1
                reuseItems: false
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationEnabled: true

                delegate: EntryDelegate {}

                // Journal: one heading per day. Notes have no sections.
                section.property: "section"
                section.criteria: ViewSection.FullString
                section.delegate: Item {
                    id: sec
                    required property string section
                    width: ListView.view ? ListView.view.width : 0
                    height: sec.section !== "" ? dayLabel.implicitHeight + Kirigami.Units.smallSpacing * 2 : 0
                    visible: sec.section !== ""
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Kirigami.Units.smallSpacing
                        anchors.rightMargin: Kirigami.Units.smallSpacing
                        PlasmaComponents3.Label {
                            id: dayLabel
                            text: root.journalDayLabel(sec.section)
                            font.weight: Font.DemiBold
                            font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05
                            font.letterSpacing: 0.4
                            color: Kirigami.Theme.textColor
                            opacity: 0.75
                        }
                        Kirigami.Separator {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            opacity: 0.35
                        }
                    }
                }
            }
        }

        PlasmaExtras.PlaceholderMessage {
            id: empty
            anchors.centerIn: parent
            width: Math.min(parent.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 20)
            visible: entryList.count === 0 && root.loadedOnce && root.journalLists.length > 0
            iconName: root.searching ? "search" : view.isJournal ? "view-pim-journal" : "view-pim-notes"
            text: root.searching ? i18n("Nothing found") : view.isJournal ? i18n("No journal entries") : i18n("No notes")
            explanation: {
                if (root.searching) {
                    return i18n("Try other words or fewer categories.")
                }
                if (view.isJournal && root.cfg.journalDays > 0) {
                    return i18np("Nothing written in the last day.", "Nothing written in the last %1 days.",
                                 root.cfg.journalDays)
                }
                return root.cfg.showAddField ? (view.isJournal ? i18n("Write a new entry into the field above.")
                                                               : i18n("Write a new note into the field above."))
                                             : ""
            }
        }

        // Sees every press but lets it through. A press on empty space or on a
        // day heading closes the open entry.
        MouseArea {
            id: entryPressWatch
            anchors.fill: parent
            z: 1
            acceptedButtons: Qt.LeftButton
            onPressed: mouse => {
                mouse.accepted = false
                if (root.besideRows(entryList, entryPressWatch, Qt.point(mouse.x, mouse.y),
                                    entryScroll.QQC2.ScrollBar.vertical)) {
                    root.pressedBeside(entryPressWatch)
                }
            }
        }
    }

    DatePicker {
        id: picker
        x: Math.round((view.width - width) / 2)
        y: 0
        allowClear: false
        onPicked: d => view.entryDate = d
    }

    PlasmaComponents3.Menu {
        id: listMenu
        Instantiator {
            model: root.writableJournalLists
            delegate: PlasmaComponents3.MenuItem {
                required property var modelData
                text: modelData.name
                checkable: true
                checked: modelData.href === view.effectiveList
                onTriggered: view.targetList = modelData.href
            }
            onObjectAdded: (index, object) => listMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => listMenu.removeItem(object)
        }
    }
}
