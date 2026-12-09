// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import ".."
import org.kde.plasma.plasmoid

KCM.SimpleKCM {
    id: page

    property alias cfg_serverUrl: urlField.text
    property alias cfg_username: userField.text
    property string cfg_authType: "auto"
    property alias cfg_verifyTls: tlsBox.checked
    property var cfg_selectedLists: []
    property string cfg_defaultList: ""
    property alias cfg_refreshMinutes: refreshSpin.value

    property var foundLists: []
    property var check: null
    property string statusText: ""
    property int statusType: Kirigami.MessageType.Information
    property bool working: backend.busy

    readonly property bool ready: urlField.text.trim() !== "" && userField.text.trim() !== ""
    readonly property var selectedWritable: foundLists.filter(l => l.writable !== false && isSelected(l.href))

    Backend {
        id: backend
    }
    Texts {
        id: texts
    }

    function args() {
        return {
            url: urlField.text.trim(),
            user: userField.text.trim(),
            auth: cfg_authType,
            insecure: !tlsBox.checked
        }
    }

    function isSelected(href) {
        const sel = cfg_selectedLists ? Array.from(cfg_selectedLists) : []
        return sel.length === 0 || sel.indexOf(href) >= 0
    }

    function toggleList(href, on) {
        const sel = cfg_selectedLists ? Array.from(cfg_selectedLists) : []
        let current = sel.length === 0 ? foundLists.map(l => l.href) : sel
        current = current.filter(h => h !== href)
        if (on) {
            current.push(href)
        }
        // Everything selected = empty list = "all lists, also new ones"
        const all = foundLists.every(l => current.indexOf(l.href) >= 0)
        cfg_selectedLists = all ? [] : current
    }

    function loadLists() {
        if (!ready) {
            return
        }
        statusType = Kirigami.MessageType.Information
        statusText = i18n("Connecting…")
        backend.run("lists", args(), function (res) {
            if (res.ok) {
                foundLists = res.lists || []
                if (foundLists.length === 0) {
                    statusType = Kirigami.MessageType.Warning
                    statusText = i18n("Connected, but this account has no task lists.")
                } else {
                    statusType = Kirigami.MessageType.Positive
                    statusText = i18np("Connected. %1 task list found.", "Connected. %1 task lists found.", foundLists.length)
                }
            } else {
                statusType = Kirigami.MessageType.Error
                statusText = texts.errorText(res.error, res.message)
            }
        })
    }

    function storePassword() {
        if (!ready) {
            return
        }
        statusType = Kirigami.MessageType.Information
        statusText = i18n("Enter the password in the dialog that just opened.")
        backend.run("store-password", Object.assign(args(), { prompt: i18n("Password for %1", "%1") }), function (res) {
            if (res.ok) {
                statusType = Kirigami.MessageType.Positive
                statusText = i18n("Password stored in KWallet.")
                loadLists()
            } else {
                statusType = res.error === "cancelled" ? Kirigami.MessageType.Information : Kirigami.MessageType.Error
                statusText = texts.errorText(res.error, res.message)
            }
        })
    }

    function runCheck() {
        backend.run("check", {}, function (res) {
            page.check = res
        })
    }

    function distroHint() {
        return i18n("Kubuntu, Debian, Ubuntu: %1", "<tt>sudo apt install kdialog python3-dbus</tt>")
             + "<br>" + i18n("Fedora: %1", "<tt>sudo dnf install kdialog python3-dbus</tt>")
             + "<br>" + i18n("Arch, Manjaro: %1", "<tt>sudo pacman -S kdialog python-dbus</tt>")
             + "<br>" + i18n("openSUSE: %1", "<tt>sudo zypper install kdialog python3-dbus-python</tt>")
    }

    Component.onCompleted: {
        runCheck()
        if (ready) {
            loadLists()
        }
    }

    Kirigami.FormLayout {

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 26
            visible: page.check !== null && !(page.check.ok && page.check.ready && page.check.recommended.length === 0)
            type: page.check && page.check.ok && page.check.ready ? Kirigami.MessageType.Information : Kirigami.MessageType.Warning
            text: {
                const c = page.check
                if (!c) {
                    return ""
                }
                if (!c.ok) {
                    return c.error === "python_missing"
                           ? i18n("Python 3 is missing. Install the package python3 and open the settings again.")
                           : texts.errorText(c.error, c.message)
                }
                let parts = []
                if (c.missing.indexOf("kdialog") >= 0) {
                    parts.push(i18n("<b>kdialog</b> is missing. It is needed to enter the password."))
                }
                if (c.missing.indexOf("wallet") >= 0) {
                    parts.push(i18n("No password store found. Hakerl needs KWallet (or a Secret Service such as GNOME Keyring with secret-tool)."))
                }
                if (c.recommended.indexOf("python3-dbus") >= 0) {
                    parts.push(i18n("Recommended: <b>python3-dbus</b>, so the password goes to KWallet without a detour."))
                }
                return parts.join("<br>") + "<br><br>" + page.distroHint()
            }
            actions: [
                Kirigami.Action {
                    text: i18n("Check again")
                    icon.name: "view-refresh"
                    onTriggered: page.runCheck()
                }
            ]
        }

        QQC2.Label {
            visible: page.check !== null && page.check.ok && page.check.ready && page.check.recommended.length === 0
            text: i18n("✓ Everything this widget needs is installed.")
            color: Kirigami.Theme.positiveTextColor
            font: Kirigami.Theme.smallFont
        }

        QQC2.TextField {
            id: urlField
            Kirigami.FormData.label: i18n("Server address:")
            Layout.fillWidth: true
            Layout.minimumWidth: Kirigami.Units.gridUnit * 18
            placeholderText: i18nc("example url", "https://dav.example.com")
            inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
        }
        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("The address of the server is usually enough. If it is not found, use the full CalDAV address, for Baïkal for example https://dav.example.com/dav.php/")
        }

        QQC2.TextField {
            id: userField
            Kirigami.FormData.label: i18n("User name:")
            Layout.fillWidth: true
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Password:")
            QQC2.Button {
                text: i18n("Store in KWallet…")
                icon.name: "kwalletmanager"
                enabled: page.ready && !page.working
                onClicked: page.storePassword()
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            text: i18n("The password is kept in KWallet only, never in the widget settings. Store it again after you change it on the server.")
        }

        QQC2.ComboBox {
            id: authCombo
            Kirigami.FormData.label: i18n("Login method:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Automatic"), value: "auto" },
                { text: i18n("Digest"), value: "digest" },
                { text: i18n("Basic"), value: "basic" }
            ]
            currentIndex: Math.max(0, indexOfValue(page.cfg_authType))
            onActivated: page.cfg_authType = currentValue
        }

        QQC2.CheckBox {
            id: tlsBox
            text: i18n("Check the server certificate (recommended)")
        }

        RowLayout {
            QQC2.Button {
                text: i18n("Test connection and load lists")
                icon.name: "network-connect"
                enabled: page.ready && !page.working
                onClicked: page.loadLists()
            }
            QQC2.BusyIndicator {
                visible: page.working
                running: visible
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                Layout.preferredWidth: Layout.preferredHeight
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            visible: page.statusText !== ""
            type: page.statusType
            text: page.statusText
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Task lists")
        }

        ColumnLayout {
            Kirigami.FormData.label: i18n("Show:")
            spacing: 0

            QQC2.Label {
                visible: page.foundLists.length === 0
                text: i18n("Test the connection to see your lists.")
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
        }

        QQC2.ComboBox {
            id: defaultCombo
            Kirigami.FormData.label: i18n("New tasks go to:")
            visible: page.selectedWritable.length > 1
            textRole: "name"
            valueRole: "href"
            model: page.selectedWritable
            currentIndex: Math.max(0, indexOfValue(page.cfg_defaultList))
            onActivated: page.cfg_defaultList = currentValue
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Sync")
        }

        QQC2.SpinBox {
            id: refreshSpin
            Kirigami.FormData.label: i18n("Refresh every:")
            from: 1
            to: 240
            textFromValue: (value, locale) => i18np("%1 minute", "%1 minutes", value)
            valueFromText: (text, locale) => parseInt(text) || 5
        }
    }

    // BEGIN generated by tools/gen_cfg_props.py, do not edit
    // Plasma passes every config key to every page; these declarations
    // keep the log free of "Setting initial properties failed".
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
