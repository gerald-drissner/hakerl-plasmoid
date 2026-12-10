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

    Texts {
        id: texts
    }

    component Section: ColumnLayout {
        property alias title: heading.text
        property alias body: bodyLabel.text
        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 34
        spacing: Kirigami.Units.smallSpacing
        Kirigami.Heading {
            id: heading
            level: 3
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.largeSpacing
            wrapMode: Text.Wrap
        }
        QQC2.Label {
            id: bodyLabel
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            onLinkActivated: link => Qt.openUrlExternally(link)
            HoverHandler {
                cursorShape: bodyLabel.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
            }
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Icon {
                source: "view-calendar-tasks"
                Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                Layout.preferredHeight: Layout.preferredWidth
            }
            ColumnLayout {
                spacing: 0
                Kirigami.Heading {
                    level: 1
                    text: texts.appName
                }
                QQC2.Label {
                    text: i18n("Version %1 · your CalDAV tasks in the panel and on the desktop", texts.version)
                    opacity: 0.8
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 34
            wrapMode: Text.Wrap
            text: i18n("“Hakerl” is Austrian for the little check mark ✔ you put next to something that is done.")
            font.italic: true
        }

        Section {
            title: i18n("Getting started")
            body: i18n("<ol><li>Open <b>Server</b> and enter the address of your CalDAV server and your user name.</li><li>Click <b>Store in KWallet…</b> and type your password.</li><li>Click <b>Test connection and load lists</b> and pick the lists you want.</li><li>Add the widget to the panel, the desktop or both.</li></ol>")
        }

        Section {
            title: i18n("Server addresses")
            body: i18n("The host name is often enough. If no lists are found, enter the full address:<ul><li><b>Baïkal:</b> https://dav.example.com/dav.php/</li><li><b>Radicale:</b> https://radicale.example.com/</li><li><b>Nextcloud:</b> https://cloud.example.com/remote.php/dav/</li><li><b>mailbox.org:</b> https://dav.mailbox.org/</li></ul>Use an app password where your provider offers one.")
        }

        Section {
            title: i18n("The same tasks on your other devices")
            body: i18n("Everything stays on your CalDAV server, so every app that speaks CalDAV sees the same tasks:<ul><li><b>Android:</b> DAVx⁵ syncs the lists, jtx Board or Tasks.org shows them. All three are open source and on F-Droid.</li><li><b>iPhone, iPad, Mac:</b> add a CalDAV account in the system settings. The lists appear in Apple Reminders.</li><li><b>Linux and Windows:</b> Thunderbird shows the tasks in its task view. On Linux also Evolution, KOrganizer and Merkuro.</li><li><b>Web:</b> the web interface of your server, if it has one, for example Nextcloud Tasks.</li></ul>The widget also shows the notes and journal entries of jtx Board. Under “Content” you choose which of tasks, notes and journal it shows.")
        }

        Section {
            title: i18n("What you need")
            body: i18n("Plasma 6, <b>python3</b> and <b>kdialog</b> (to enter the password). Recommended: <b>python3-dbus</b>. The <b>Server</b> page checks this for you and shows the install command for your system.<br>Kubuntu, Debian: <tt>sudo apt install python3 kdialog python3-dbus</tt>")
        }

        Section {
            title: i18n("Tips")
            body: i18n("<ul><li>Click a task to see the details and to edit it. A click on empty space, a second click on the task or <b>Esc</b> closes it again.</li><li>Right click a task: status, due date, priority, subtask, delete.</li><li>Middle click on the panel icon syncs at once.</li><li>The dot at the bottom: <b>green</b> everything is synced, the ring fills up until the next sync. <b>Orange</b> offline view, <b>red</b> error. Click it to sync now.</li><li>Recurring tasks move to their next date when you check them off.</li></ul>")
        }

        Section {
            title: i18nc("help section title", "Search")
            body: i18n("<ul><li>Click the magnifier in the header or press <b>Ctrl+F</b>. The list keeps only what contains every word you type, in the title, the text or the categories. Upper and lower case and accents do not matter.</li><li>The button with the tag next to the field lists the categories of the shown list. With several chosen, an entry needs all of them. If categories are shown under the entries (Display), a click on one searches for it too.</li><li>The journal is searched as a whole, also beyond the days set under Content.</li><li><b>Esc</b> empties the field, a second Esc closes the search.</li></ul>")
        }

        Section {
            title: i18n("Size")
            body: i18n("<ul><li><b>On the desktop:</b> in edit mode, drag the edge of the widget. When it gets narrow, the tabs show only their symbols and the buttons for new entries move below the field. Narrower still, the widget turns into its symbol, and a click opens the list.</li><li><b>In the panel:</b> drag the edge of the popup. Plasma remembers the size.</li></ul>")
        }

        Section {
            title: i18n("Privacy")
            body: i18n("Your tasks travel only between this computer and your server. The password stays in KWallet. For the offline view a copy of the last list is kept in <tt>~/.cache/caldav-tasks/</tt>, readable only by you.")
        }

        Section {
            title: i18n("License")
            body: (texts.projectUrl !== "" ? i18n("Free software under the GPL 3.0 or later. Source code, bug reports and translations: <a href=\"%1\">%1</a>", texts.projectUrl)
                                           : i18n("Free software under the GPL 3.0 or later."))
                  + "<br>© 2026 Gerald Drißner · <a href=\"" + texts.website + "\">drissner.media</a>"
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
