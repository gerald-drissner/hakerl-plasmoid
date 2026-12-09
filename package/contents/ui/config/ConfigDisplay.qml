// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.kquickcontrols as KQuickControls
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import "../Colors.js" as Colors

KCM.SimpleKCM {
    id: page

    property alias cfg_title: titleField.text
    property alias cfg_showHeader: headerBox.checked
    property alias cfg_showAddField: addBox.checked
    property alias cfg_showFooter: footerBox.checked
    property alias cfg_showSearch: searchBox.checked
    property string cfg_sortOrder: "due"
    property string cfg_groupBy: "due"
    property string cfg_showCompleted: "today"
    property alias cfg_dueWithinDays: withinSpin.value
    property alias cfg_showUndated: undatedBox.checked
    property alias cfg_hideFutureStart: futureBox.checked
    property string cfg_subtasks: "indent"
    property alias cfg_showListName: listNameBox.checked
    property alias cfg_showPriority: priorityBox.checked
    property alias cfg_showDescription: descBox.checked
    property string cfg_categoryStyle: "chips"
    property string cfg_categoryColors: "auto"
    property string cfg_categoryColorMap: ""
    property string cfg_statusDisplay: "special"
    property alias cfg_relativeDates: relativeBox.checked
    property alias cfg_dateFormat: formatField.text
    property alias cfg_highlightOverdue: overdueBox.checked
    property alias cfg_highlightToday: todayBox.checked
    property string cfg_colorMode: "theme"
    property alias cfg_colorOverdue: overdueColor.color
    property alias cfg_colorToday: todayColor.color
    property alias cfg_colorProgress: progressColor.color
    property alias cfg_tintStrength: tintSpin.value
    property alias cfg_compactRows: compactBox.checked
    property alias cfg_fontScale: fontSpin.value
    property string cfg_backgroundStyle: "standard"
    property int cfg_backgroundOpacity: 70

    // The widget background only exists on the desktop; in the panel Plasma
    // always draws the popup with the theme background.
    readonly property bool onDesktop: Plasmoid.formFactor === PlasmaCore.Types.Planar

    // Own category colours as [{ name, color }], sorted by name. Stored as
    // JSON in categoryColorMap; the names keep the spelling they were added with.
    readonly property var ownColors: {
        let raw = {}
        try {
            raw = JSON.parse(String(page.cfg_categoryColorMap || "").trim() || "{}") || {}
        } catch (e) {
            raw = {}
        }
        return Object.keys(raw)
            .filter(name => Colors.fold(name) !== "" && /^#[0-9a-fA-F]{6}$/.test(String(raw[name])))
            .map(name => ({ name: name, color: String(raw[name]) }))
            .sort((a, b) => a.name.localeCompare(b.name))
    }
    // Categories of the last sync that have no own colour yet.
    readonly property var freeCategories: {
        const taken = ownColors.map(o => Colors.fold(o.name))
        const seen = Plasmoid.configuration.seenCategories ? Array.from(Plasmoid.configuration.seenCategories) : []
        return seen.filter(name => taken.indexOf(Colors.fold(name)) < 0)
    }

    // Sets (or with an empty colour removes) the own colour of a category.
    // An existing entry with another spelling of the same name is replaced.
    function setOwnColor(name, color) {
        const out = {}
        for (const o of ownColors) {
            if (Colors.fold(o.name) !== Colors.fold(name)) {
                out[o.name] = o.color
            }
        }
        if (color !== "") {
            out[name.trim()] = color
        }
        cfg_categoryColorMap = Object.keys(out).length > 0 ? JSON.stringify(out) : ""
    }

    Kirigami.FormLayout {

        QQC2.TextField {
            id: titleField
            Kirigami.FormData.label: i18n("Title:")
            placeholderText: i18n("automatic")
        }

        QQC2.CheckBox {
            id: headerBox
            Kirigami.FormData.label: i18n("Show:")
            text: i18n("Header with title and buttons")
        }
        QQC2.CheckBox {
            id: addBox
            text: i18n("Field for new tasks")
        }
        QQC2.CheckBox {
            id: footerBox
            text: i18n("Time of the last sync")
        }
        QQC2.CheckBox {
            id: searchBox
            text: i18n("Search button (Ctrl+F)")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Order and filter")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Sort by:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Due date"), value: "due" },
                { text: i18n("Priority"), value: "priority" },
                { text: i18n("Title"), value: "title" },
                { text: i18n("Newest first"), value: "created" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_sortOrder))
            onActivated: page.cfg_sortOrder = currentValue
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Group by:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Due (overdue, today, tomorrow …)"), value: "due" },
                { text: i18n("List"), value: "list" },
                { text: i18n("No groups"), value: "none" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_groupBy))
            onActivated: page.cfg_groupBy = currentValue
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Completed tasks:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Hide"), value: "never" },
                { text: i18n("Show those completed today"), value: "today" },
                { text: i18n("Show those of the last 7 days"), value: "week" },
                { text: i18n("Show all"), value: "always" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_showCompleted))
            onActivated: page.cfg_showCompleted = currentValue
        }

        QQC2.SpinBox {
            id: withinSpin
            Kirigami.FormData.label: i18n("Only due within:")
            from: 0
            to: 365
            textFromValue: (value, locale) => value === 0 ? i18n("no limit") : i18np("%1 day", "%1 days", value)
            valueFromText: (text, locale) => parseInt(text) || 0
        }

        QQC2.CheckBox {
            id: undatedBox
            text: i18n("Show tasks without a due date")
        }
        QQC2.CheckBox {
            id: futureBox
            text: i18n("Hide tasks that start later")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Subtasks:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Indented below their parent"), value: "indent" },
                { text: i18n("As normal tasks"), value: "flat" },
                { text: i18n("Hide"), value: "hide" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_subtasks))
            onActivated: page.cfg_subtasks = currentValue
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Each entry")
        }

        QQC2.CheckBox {
            id: listNameBox
            Kirigami.FormData.label: i18n("Show:")
            text: i18n("List name (with several lists)")
        }
        QQC2.CheckBox {
            id: priorityBox
            text: i18n("Priority mark")
        }
        QQC2.CheckBox {
            id: descBox
            text: i18n("First line of the notes")
        }
        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Categories:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("As small labels"), value: "chips" },
                { text: i18n("As text"), value: "text" },
                { text: i18n("Hidden"), value: "off" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_categoryStyle))
            onActivated: page.cfg_categoryStyle = currentValue
        }
        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Category colours:")
            visible: page.cfg_categoryStyle === "chips"
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Each its own colour"), value: "auto" },
                { text: i18n("Accent colour of the colour scheme"), value: "accent" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_categoryColors))
            onActivated: page.cfg_categoryColors = currentValue
        }
        ColumnLayout {
            Kirigami.FormData.label: i18n("Own colours:")
            visible: page.cfg_categoryStyle === "chips"
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: page.ownColors
                RowLayout {
                    id: ownRow
                    required property var modelData
                    spacing: Kirigami.Units.smallSpacing
                    KQuickControls.ColorButton {
                        color: ownRow.modelData.color
                        showAlphaChannel: false
                        dialogTitle: i18n("Colour for “%1”", ownRow.modelData.name)
                        onAccepted: picked => page.setOwnColor(ownRow.modelData.name, Colors.hex(picked))
                        Accessible.name: dialogTitle
                    }
                    QQC2.Label {
                        text: ownRow.modelData.name
                        elide: Text.ElideRight
                        Layout.maximumWidth: Kirigami.Units.gridUnit * 12
                        textFormat: Text.PlainText
                    }
                    QQC2.ToolButton {
                        icon.name: "edit-delete-remove"
                        display: QQC2.AbstractButton.IconOnly
                        text: i18n("Remove the own colour of “%1”", ownRow.modelData.name)
                        onClicked: page.setOwnColor(ownRow.modelData.name, "")
                        QQC2.ToolTip.text: text
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }
            }
            RowLayout {
                spacing: Kirigami.Units.smallSpacing
                QQC2.ComboBox {
                    id: newCategory
                    editable: true
                    model: page.freeCategories
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                    Accessible.name: i18n("Category name")
                    QQC2.ToolTip.text: i18n("Category name")
                    QQC2.ToolTip.visible: hovered && editText === ""
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    // empty until something is typed or picked; after an add
                    // the list gets shorter, then the field is emptied again
                    currentIndex: -1
                    function clear() {
                        currentIndex = -1
                        editText = ""
                    }
                    onCountChanged: Qt.callLater(clear)
                }
                QQC2.Button {
                    text: i18n("Add colour")
                    icon.name: "list-add"
                    enabled: newCategory.editText.trim() !== ""
                    onClicked: {
                        const name = newCategory.editText.trim()
                        page.setOwnColor(name, Colors.hex(Colors.autoTone(name)))
                        newCategory.clear()
                    }
                }
            }
        }
        QQC2.Label {
            visible: page.cfg_categoryStyle === "chips"
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("With “Each its own colour”, a category gets a fixed colour from its name, the same on every computer. Own colours come first: add a category, then click its colour to change it.")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Status:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Only “In progress” and “Cancelled”"), value: "special" },
                { text: i18n("Always"), value: "always" },
                { text: i18n("Never"), value: "never" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_statusDisplay))
            onActivated: page.cfg_statusDisplay = currentValue
        }

        QQC2.CheckBox {
            id: relativeBox
            Kirigami.FormData.label: i18n("Dates:")
            text: i18n("Relative (today, tomorrow, 2 days overdue)")
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Date format:")
            QQC2.TextField {
                id: formatField
                placeholderText: i18n("automatic")
                Layout.preferredWidth: Kirigami.Units.gridUnit * 8
            }
            QQC2.Label {
                text: i18n("Example: %1", formatField.text.trim() !== ""
                           ? new Date().toLocaleDateString(Qt.locale(), formatField.text.trim())
                           : new Date().toLocaleDateString(Qt.locale(), i18nc("date format of this year, Qt syntax", "ddd d MMM")))
                opacity: 0.75
            }
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("Qt date format, for example dd.MM.yyyy or ddd, d. MMMM")
        }

        QQC2.CheckBox {
            id: overdueBox
            Kirigami.FormData.label: i18n("Highlight:")
            text: i18n("Overdue tasks in red")
        }
        QQC2.CheckBox {
            id: todayBox
            text: i18n("Tasks due today in orange")
        }

        QQC2.ComboBox {
            id: colorModeCombo
            Kirigami.FormData.label: i18n("Colours:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("From the colour scheme (recommended)"), value: "theme" },
                { text: i18n("Own colours"), value: "custom" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_colorMode))
            onActivated: page.cfg_colorMode = currentValue
        }
        RowLayout {
            visible: page.cfg_colorMode === "custom"
            spacing: Kirigami.Units.largeSpacing
            KQuickControls.ColorButton {
                id: overdueColor
                dialogTitle: i18n("Overdue")
            }
            QQC2.Label { text: i18n("Overdue") }
            KQuickControls.ColorButton {
                id: todayColor
                dialogTitle: i18n("Today")
            }
            QQC2.Label { text: i18n("Today") }
            KQuickControls.ColorButton {
                id: progressColor
                dialogTitle: i18nc("task status", "In progress")
            }
            QQC2.Label { text: i18nc("task status", "In progress") }
        }
        QQC2.SpinBox {
            id: tintSpin
            Kirigami.FormData.label: i18n("Background tint:")
            from: 0
            to: 40
            stepSize: 2
            textFromValue: (value, locale) => value === 0 ? i18n("none, coloured text only") : value + " %"
            valueFromText: (text, locale) => parseInt(text) || 0
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("Colours from the colour scheme follow light and dark themes by themselves. The text in the coloured labels is drawn lighter on dark and darker on light backgrounds, as far as needed for good contrast.")
        }

        QQC2.CheckBox {
            id: compactBox
            Kirigami.FormData.label: i18n("Layout:")
            text: i18n("Compact rows")
        }
        QQC2.SpinBox {
            id: fontSpin
            Kirigami.FormData.label: i18n("Text size:")
            from: 70
            to: 160
            stepSize: 5
            textFromValue: (value, locale) => value + " %"
            valueFromText: (text, locale) => parseInt(text) || 100
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Widget background")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Background:")
            enabled: page.onDesktop
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Plasma theme (frosted glass with Breeze)"), value: "standard" },
                { text: i18n("Plasma theme, translucent"), value: "translucent" },
                { text: i18n("Own panel with adjustable opacity"), value: "custom" },
                { text: i18n("No background, with shadow"), value: "shadow" },
                { text: i18n("No background, no shadow"), value: "none" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_backgroundStyle))
            onActivated: page.cfg_backgroundStyle = currentValue
        }
        RowLayout {
            Kirigami.FormData.label: i18n("Opacity:")
            visible: page.cfg_backgroundStyle === "custom"
            enabled: page.onDesktop
            QQC2.Slider {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                from: 0
                to: 100
                stepSize: 5
                snapMode: QQC2.Slider.SnapAlways
                value: page.cfg_backgroundOpacity
                onMoved: page.cfg_backgroundOpacity = Math.round(value)
                Accessible.name: i18n("Opacity:")
            }
            QQC2.Label {
                text: page.cfg_backgroundOpacity + " %"
                Layout.minimumWidth: Kirigami.Units.gridUnit * 2.5
            }
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: page.onDesktop
                  ? i18n("With desktop effects switched on, Breeze shows the theme background as frosted glass. The own panel takes its colour from the colour scheme. The button “Show/Hide background” in Plasma’s edit mode changes this setting too.")
                  : i18n("Only for the widget on the desktop. In the panel the popup always has the background of the Plasma theme.")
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
    property var cfg_seenCategories
    property var cfg_showTasks
    property var cfg_showNotes
    property var cfg_showJournal
    property var cfg_selectedJournalLists
    property var cfg_defaultJournalList
    property var cfg_journalDays
    property var cfg_notesSort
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
        cfg_seenCategories = Plasmoid.configuration.seenCategories
        cfg_showTasks = Plasmoid.configuration.showTasks
        cfg_showNotes = Plasmoid.configuration.showNotes
        cfg_showJournal = Plasmoid.configuration.showJournal
        cfg_selectedJournalLists = Plasmoid.configuration.selectedJournalLists
        cfg_defaultJournalList = Plasmoid.configuration.defaultJournalList
        cfg_journalDays = Plasmoid.configuration.journalDays
        cfg_notesSort = Plasmoid.configuration.notesSort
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
