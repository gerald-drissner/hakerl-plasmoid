// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasmoid
import ".."

KCM.SimpleKCM {
    id: page

    property alias cfg_showTasks: tasksBox.checked
    property alias cfg_showNotes: notesBox.checked
    property alias cfg_showJournal: journalBox.checked
    property var cfg_selectedJournalLists: []
    property string cfg_defaultJournalList: ""
    property alias cfg_journalDays: daysSpin.value
    property string cfg_notesSort: "modified"

    property var foundLists: []
    property bool listsLoaded: false
    property string statusText: ""
    property int statusType: Kirigami.MessageType.Information
    // set when the last area was switched off and tasks came back on
    property bool fellBack: false

    readonly property bool anyOn: notesBox.checked || journalBox.checked
    readonly property bool serverReady: String(Plasmoid.configuration.serverUrl).trim() !== ""
                                        && String(Plasmoid.configuration.username).trim() !== ""
    readonly property var selectedWritable: foundLists.filter(l => l.writable !== false && isSelected(l.href))

    Backend {
        id: backend
    }
    Texts {
        id: texts
    }

    // The server settings as saved; this page does not change them.
    function args() {
        return {
            url: String(Plasmoid.configuration.serverUrl).trim(),
            user: String(Plasmoid.configuration.username).trim(),
            auth: String(Plasmoid.configuration.authType) || "auto",
            insecure: !Plasmoid.configuration.verifyTls
        }
    }

    function isSelected(href) {
        const sel = cfg_selectedJournalLists ? Array.from(cfg_selectedJournalLists) : []
        return sel.length === 0 || sel.indexOf(href) >= 0
    }

    function toggleList(href, on) {
        const sel = cfg_selectedJournalLists ? Array.from(cfg_selectedJournalLists) : []
        let current = sel.length === 0 ? foundLists.map(l => l.href) : sel
        current = current.filter(h => h !== href)
        if (on) {
            current.push(href)
        }
        // Everything selected = empty list = "all lists, also new ones"
        const all = foundLists.every(l => current.indexOf(l.href) >= 0)
        cfg_selectedJournalLists = all ? [] : current
    }

    // At least one area stays on. Switching off the last one brings the tasks back.
    function keepOneOn() {
        if (!tasksBox.checked && !notesBox.checked && !journalBox.checked) {
            tasksBox.checked = true
            fellBack = true
        } else if (tasksBox.checked && (notesBox.checked || journalBox.checked)) {
            fellBack = false
        }
    }

    function loadLists() {
        if (!serverReady) {
            statusType = Kirigami.MessageType.Information
            statusText = i18n("Set up the server first.")
            return
        }
        statusType = Kirigami.MessageType.Information
        statusText = i18n("Connecting…")
        backend.run("lists", args(), function (res) {
            if (res.ok) {
                foundLists = res.journalLists || []
                listsLoaded = true
                if (foundLists.length === 0) {
                    statusType = Kirigami.MessageType.Warning
                    statusText = i18n("This account has no list for notes and journal entries yet.")
                } else {
                    statusType = Kirigami.MessageType.Positive
                    statusText = i18np("%1 list for notes and journal entries found.",
                                       "%1 lists for notes and journal entries found.", foundLists.length)
                }
            } else {
                statusType = Kirigami.MessageType.Error
                statusText = texts.errorText(res.error, res.message)
            }
        })
    }

    Component.onCompleted: {
        if (serverReady) {
            loadLists()
        }
    }

    Kirigami.FormLayout {

        QQC2.CheckBox {
            id: tasksBox
            Kirigami.FormData.label: i18n("Show:")
            text: i18n("Tasks")
            onToggled: page.keepOneOn()
        }
        QQC2.CheckBox {
            id: notesBox
            text: i18n("Notes")
            onToggled: page.keepOneOn()
        }
        QQC2.CheckBox {
            id: journalBox
            text: i18n("Journal")
            onToggled: page.keepOneOn()
        }
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: page.fellBack
            type: Kirigami.MessageType.Warning
            text: i18n("At least one of the three has to stay on, so the tasks are switched on again.")
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("Notes and journal entries are stored the way jtx Board stores them: notes without a date, journal entries with one. With more than one area switched on, tabs at the top of the widget switch between them.")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Lists for notes and journal")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: page.anyOn && page.statusText !== ""
            type: page.statusType
            text: page.statusText
        }

        ColumnLayout {
            Kirigami.FormData.label: i18n("Show:")
            enabled: page.anyOn
            spacing: 0

            QQC2.Label {
                visible: !page.listsLoaded
                text: i18n("Load the lists to choose.")
                opacity: 0.75
            }

            Repeater {
                model: page.foundLists
                delegate: RowLayout {
                    required property var modelData
                    Rectangle {
                        Layout.preferredWidth: Kirigami.Units.iconSizes.small * 0.7
                        Layout.preferredHeight: Layout.preferredWidth
                        radius: width / 2
                        color: modelData.color || Kirigami.Theme.disabledTextColor
                    }
                    QQC2.CheckBox {
                        text: modelData.writable === false ? i18n("%1 (read only)", modelData.name) : modelData.name
                        checked: page.isSelected(modelData.href)
                        onToggled: page.toggleList(modelData.href, checked)
                    }
                }
            }

            QQC2.Button {
                Layout.topMargin: Kirigami.Units.smallSpacing
                text: i18n("Load lists")
                icon.name: "view-refresh"
                enabled: page.serverReady && !backend.busy
                onClicked: page.loadLists()
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("New entries go to:")
            visible: page.selectedWritable.length > 1
            enabled: page.anyOn
            textRole: "name"
            valueRole: "href"
            model: page.selectedWritable
            currentIndex: Math.max(0, indexOfValue(page.cfg_defaultJournalList))
            onActivated: page.cfg_defaultJournalList = currentValue
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("In Baïkal a calendar takes notes and journal entries only when “Notes” is ticked for it in the admin area. DAVx⁵ and jtx Board can also create such a list on the server.")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Display")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Sort notes by:")
            enabled: notesBox.checked
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Last change, newest first"), value: "modified" },
                { text: i18n("Created, newest first"), value: "created" },
                { text: i18n("Title"), value: "title" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_notesSort))
            onActivated: page.cfg_notesSort = currentValue
        }

        QQC2.SpinBox {
            id: daysSpin
            Kirigami.FormData.label: i18n("Journal shows:")
            enabled: journalBox.checked
            from: 0
            to: 3650
            textFromValue: (value, locale) => value === 0 ? i18n("all entries")
                                                          : i18np("the last day", "the last %1 days", value)
            valueFromText: (text, locale) => parseInt(text) || 0
        }
    }

    // BEGIN generated by tools/gen_cfg_props.py, do not edit
    // Plasma passes every config key to every page; these declarations
    // keep the log free of "Setting initial properties failed".
    property var cfg_serverUrl
    property var cfg_username
    property var cfg_authType
    property var cfg_verifyTls
    property var cfg_selectedLists
    property var cfg_defaultList
    property var cfg_refreshMinutes
    property var cfg_title
    property var cfg_showHeader
    property var cfg_showAddField
    property var cfg_showFooter
    property var cfg_sortOrder
    property var cfg_groupBy
    property var cfg_showCompleted
    property var cfg_dueWithinDays
    property var cfg_showUndated
    property var cfg_hideFutureStart
    property var cfg_subtasks
    property var cfg_showListName
    property var cfg_showPriority
    property var cfg_showDescription
    property var cfg_categoryStyle
    property var cfg_categoryColors
    property var cfg_categoryColorMap
    property var cfg_seenCategories
    property var cfg_showSearch
    property var cfg_statusDisplay
    property var cfg_relativeDates
    property var cfg_dateFormat
    property var cfg_highlightOverdue
    property var cfg_highlightToday
    property var cfg_colorMode
    property var cfg_colorOverdue
    property var cfg_colorToday
    property var cfg_colorProgress
    property var cfg_tintStrength
    property var cfg_compactRows
    property var cfg_fontScale
    property var cfg_backgroundStyle
    property var cfg_backgroundOpacity
    property var cfg_lastView
    property var cfg_icon
    property var cfg_badgeMode
    property var cfg_hideBadgeWhenZero
    property var cfg_tooltipList
    property var cfg_newTaskDue
    property var cfg_newTaskStatus
    property var cfg_advanceRecurring
    property var cfg_confirmDelete
    property var cfg_settleSeconds
    property var cfg_refreshOnOpen
    property var cfg_notifyAtDueTime
    property var cfg_notifyDailySummary
    property var cfg_dailySummaryHour
    property var cfg_lastSummaryDate
    property var cfg_notifiedKeys
    property var cfg_serverUrlDefault
    property var cfg_usernameDefault
    property var cfg_authTypeDefault
    property var cfg_verifyTlsDefault
    property var cfg_selectedListsDefault
    property var cfg_defaultListDefault
    property var cfg_refreshMinutesDefault
    property var cfg_titleDefault
    property var cfg_showHeaderDefault
    property var cfg_showAddFieldDefault
    property var cfg_showFooterDefault
    property var cfg_sortOrderDefault
    property var cfg_groupByDefault
    property var cfg_showCompletedDefault
    property var cfg_dueWithinDaysDefault
    property var cfg_showUndatedDefault
    property var cfg_hideFutureStartDefault
    property var cfg_subtasksDefault
    property var cfg_showListNameDefault
    property var cfg_showPriorityDefault
    property var cfg_showDescriptionDefault
    property var cfg_categoryStyleDefault
    property var cfg_categoryColorsDefault
    property var cfg_categoryColorMapDefault
    property var cfg_seenCategoriesDefault
    property var cfg_showSearchDefault
    property var cfg_statusDisplayDefault
    property var cfg_relativeDatesDefault
    property var cfg_dateFormatDefault
    property var cfg_highlightOverdueDefault
    property var cfg_highlightTodayDefault
    property var cfg_colorModeDefault
    property var cfg_colorOverdueDefault
    property var cfg_colorTodayDefault
    property var cfg_colorProgressDefault
    property var cfg_tintStrengthDefault
    property var cfg_compactRowsDefault
    property var cfg_fontScaleDefault
    property var cfg_backgroundStyleDefault
    property var cfg_backgroundOpacityDefault
    property var cfg_showTasksDefault
    property var cfg_showNotesDefault
    property var cfg_showJournalDefault
    property var cfg_selectedJournalListsDefault
    property var cfg_defaultJournalListDefault
    property var cfg_journalDaysDefault
    property var cfg_notesSortDefault
    property var cfg_lastViewDefault
    property var cfg_iconDefault
    property var cfg_badgeModeDefault
    property var cfg_hideBadgeWhenZeroDefault
    property var cfg_tooltipListDefault
    property var cfg_newTaskDueDefault
    property var cfg_newTaskStatusDefault
    property var cfg_advanceRecurringDefault
    property var cfg_confirmDeleteDefault
    property var cfg_settleSecondsDefault
    property var cfg_refreshOnOpenDefault
    property var cfg_notifyAtDueTimeDefault
    property var cfg_notifyDailySummaryDefault
    property var cfg_dailySummaryHourDefault
    property var cfg_lastSummaryDateDefault
    property var cfg_notifiedKeysDefault

    // Apply writes every cfg_ property of this page. Keys of other pages
    // and of the widget itself get their current value first, so Apply
    // never overwrites them with the copy taken when the page opened.
    function saveConfig() {
        cfg_serverUrl = Plasmoid.configuration.serverUrl
        cfg_username = Plasmoid.configuration.username
        cfg_authType = Plasmoid.configuration.authType
        cfg_verifyTls = Plasmoid.configuration.verifyTls
        cfg_selectedLists = Plasmoid.configuration.selectedLists
        cfg_defaultList = Plasmoid.configuration.defaultList
        cfg_refreshMinutes = Plasmoid.configuration.refreshMinutes
        cfg_title = Plasmoid.configuration.title
        cfg_showHeader = Plasmoid.configuration.showHeader
        cfg_showAddField = Plasmoid.configuration.showAddField
        cfg_showFooter = Plasmoid.configuration.showFooter
        cfg_sortOrder = Plasmoid.configuration.sortOrder
        cfg_groupBy = Plasmoid.configuration.groupBy
        cfg_showCompleted = Plasmoid.configuration.showCompleted
        cfg_dueWithinDays = Plasmoid.configuration.dueWithinDays
        cfg_showUndated = Plasmoid.configuration.showUndated
        cfg_hideFutureStart = Plasmoid.configuration.hideFutureStart
        cfg_subtasks = Plasmoid.configuration.subtasks
        cfg_showListName = Plasmoid.configuration.showListName
        cfg_showPriority = Plasmoid.configuration.showPriority
        cfg_showDescription = Plasmoid.configuration.showDescription
        cfg_categoryStyle = Plasmoid.configuration.categoryStyle
        cfg_categoryColors = Plasmoid.configuration.categoryColors
        cfg_categoryColorMap = Plasmoid.configuration.categoryColorMap
        cfg_seenCategories = Plasmoid.configuration.seenCategories
        cfg_showSearch = Plasmoid.configuration.showSearch
        cfg_statusDisplay = Plasmoid.configuration.statusDisplay
        cfg_relativeDates = Plasmoid.configuration.relativeDates
        cfg_dateFormat = Plasmoid.configuration.dateFormat
        cfg_highlightOverdue = Plasmoid.configuration.highlightOverdue
        cfg_highlightToday = Plasmoid.configuration.highlightToday
        cfg_colorMode = Plasmoid.configuration.colorMode
        cfg_colorOverdue = Plasmoid.configuration.colorOverdue
        cfg_colorToday = Plasmoid.configuration.colorToday
        cfg_colorProgress = Plasmoid.configuration.colorProgress
        cfg_tintStrength = Plasmoid.configuration.tintStrength
        cfg_compactRows = Plasmoid.configuration.compactRows
        cfg_fontScale = Plasmoid.configuration.fontScale
        cfg_backgroundStyle = Plasmoid.configuration.backgroundStyle
        cfg_backgroundOpacity = Plasmoid.configuration.backgroundOpacity
        cfg_lastView = Plasmoid.configuration.lastView
        cfg_icon = Plasmoid.configuration.icon
        cfg_badgeMode = Plasmoid.configuration.badgeMode
        cfg_hideBadgeWhenZero = Plasmoid.configuration.hideBadgeWhenZero
        cfg_tooltipList = Plasmoid.configuration.tooltipList
        cfg_newTaskDue = Plasmoid.configuration.newTaskDue
        cfg_newTaskStatus = Plasmoid.configuration.newTaskStatus
        cfg_advanceRecurring = Plasmoid.configuration.advanceRecurring
        cfg_confirmDelete = Plasmoid.configuration.confirmDelete
        cfg_settleSeconds = Plasmoid.configuration.settleSeconds
        cfg_refreshOnOpen = Plasmoid.configuration.refreshOnOpen
        cfg_notifyAtDueTime = Plasmoid.configuration.notifyAtDueTime
        cfg_notifyDailySummary = Plasmoid.configuration.notifyDailySummary
        cfg_dailySummaryHour = Plasmoid.configuration.dailySummaryHour
        cfg_lastSummaryDate = Plasmoid.configuration.lastSummaryDate
        cfg_notifiedKeys = Plasmoid.configuration.notifiedKeys
    }
    // END generated
}
