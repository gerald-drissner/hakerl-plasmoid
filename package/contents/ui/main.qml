// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property var selectedLists: cfg.selectedLists ? Array.from(cfg.selectedLists) : []
    readonly property bool configured: String(cfg.serverUrl).trim() !== "" && String(cfg.username).trim() !== ""

    property var lists: []
    property var counts: ({ open: 0, overdue: 0, today: 0, done: 0 })
    property bool loading: false
    property bool loadedOnce: false
    property bool stale: false
    property string errorCode: ""
    property string errorMessage: ""
    property string actionError: ""
    property int fetchedAt: 0
    property real lastSyncMs: 0
    property int pendingOps: 0
    property var listErrors: []

    // UI state that must survive a reload
    property string expandedHref: ""
    property string editingHref: ""
    property string deleteHref: ""
    property bool reloadDeferred: false
    readonly property int shownListCount: selectedLists.length > 0 ? selectedLists.length : lists.length

    readonly property int badgeCount: {
        switch (String(cfg.badgeMode)) {
        case "open": return counts.open
        case "overdue": return counts.overdue
        case "none": return 0
        default: return counts.overdue + counts.today
        }
    }
    readonly property var writableLists: lists.filter(l => l.writable !== false
                                                      && (selectedLists.length === 0 || selectedLists.indexOf(l.href) >= 0))
    readonly property string addTarget: {
        const wanted = String(cfg.defaultList)
        if (wanted && writableLists.some(l => l.href === wanted)) {
            return wanted
        }
        return writableLists.length > 0 ? writableLists[0].href : ""
    }

    ListModel {
        id: taskModel
    }
    property alias tasksModel: taskModel

    Plasmoid.icon: String(cfg.icon) || "view-calendar-tasks"
    Plasmoid.backgroundHints: PlasmaCore.Types.DefaultBackground | PlasmaCore.Types.ConfigurableBackground

    toolTipMainText: String(cfg.title) || i18n("Tasks")
    toolTipSubText: tooltipText()
    toolTipTextFormat: Text.PlainText

    switchWidth: Kirigami.Units.gridUnit * 14
    switchHeight: Kirigami.Units.gridUnit * 14

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh")
            icon.name: "view-refresh"
            onTriggered: root.reload()
        }
    ]

    Backend {
        id: backendItem
    }

    Texts {
        id: texts
    }

    // ----------------------------------------------------------------- data

    function commonArgs() {
        return {
            url: String(cfg.serverUrl).trim(),
            user: String(cfg.username).trim(),
            auth: String(cfg.authType) || "auto",
            insecure: !cfg.verifyTls
        }
    }

    function viewArgs() {
        return Object.assign(commonArgs(), {
            lists: selectedLists,
            sort: String(cfg.sortOrder),
            group: String(cfg.groupBy),
            showCompleted: String(cfg.showCompleted),
            dueWithinDays: cfg.dueWithinDays,
            showUndated: cfg.showUndated,
            hideFutureStart: cfg.hideFutureStart,
            subtasks: String(cfg.subtasks)
        })
    }

    function finishEditing() {
        editingHref = ""
        if (reloadDeferred) {
            reloadDeferred = false
            reload()
        }
    }

    function reload(force) {
        if (editingHref !== "" && !force) {
            // Do not throw away what the user is typing.
            reloadDeferred = true
            return
        }
        if (!configured) {
            taskModel.clear()
            counts = { open: 0, overdue: 0, today: 0, done: 0 }
            errorCode = "not_configured"
            return
        }
        if (loading) {
            reloadAgain = true
            return
        }
        loading = true
        backendItem.run("tasks", viewArgs(), function (res) {
            loading = false
            lastSyncMs = Date.now()
            refreshTimer.restart()
            if (res.ok) {
                applyTasks(res)
                stale = !!res.stale
                errorCode = res.stale ? (res.staleError || "") : ""
                errorMessage = res.stale ? (res.staleMessage || "") : ""
                listErrors = res.listErrors || []
                fetchedAt = res.fetchedAt || 0
                lists = res.lists || []
                loadedOnce = true
                notifier.check()
            } else {
                errorCode = res.error || "internal"
                errorMessage = res.message || ""
            }
            if (reloadAgain) {
                reloadAgain = false
                reload()
            }
        })
    }
    property bool reloadAgain: false

    function applyTasks(res) {
        const rows = res.tasks || []
        const items = rows.map(t => ({
                href: t.href,
                etag: t.etag || "",
                uid: t.uid || "",
                summary: t.summary || "",
                description: t.description || "",
                done: !!t.done,
                cancelled: !!t.cancelled,
                status: t.status || "",
                percent: t.percent || 0,
                priority: t.priority || 0,
                hasDue: !!t.due,
                dueDate: t.due ? t.due.date : "",
                dueTime: t.due ? t.due.time : "",
                dueAllDay: t.due ? !!t.due.allDay : true,
                dueTs: t.due ? t.due.ts : 0,
                section: t.section || "",
                group: t.group || "",
                depth: t.depth || 0,
                listHref: t.list || "",
                listName: t.listName || "",
                listColor: t.listColor || "",
                categories: (t.categories || []).join(", "),
                recurring: !!t.recurring,
                parentUid: t.parent || "",
                busy: false
            }))
        let sameOrder = items.length === taskModel.count
        for (let i = 0; sameOrder && i < items.length; ++i) {
            sameOrder = taskModel.get(i).href === items[i].href
        }
        if (sameOrder) {
            // Update in place: keeps scroll position and open details.
            for (let i = 0; i < items.length; ++i) {
                taskModel.set(i, items[i])
            }
        } else {
            taskModel.clear()
            for (const item of items) {
                taskModel.append(item)
            }
        }
        const hrefs = items.map(it => it.href)
        if (expandedHref && hrefs.indexOf(expandedHref) < 0) {
            expandedHref = ""
        }
        if (deleteHref && hrefs.indexOf(deleteHref) < 0) {
            deleteHref = ""
        }
        if (editingHref && hrefs.indexOf(editingHref) < 0) {
            editingHref = ""
        }
        counts = res.counts || { open: 0, overdue: 0, today: 0, done: 0 }
    }

    function indexOfHref(href) {
        for (let i = 0; i < taskModel.count; ++i) {
            if (taskModel.get(i).href === href) {
                return i
            }
        }
        return -1
    }

    function finishOp(res, href) {
        pendingOps = Math.max(0, pendingOps - 1)
        const i = indexOfHref(href)
        if (i >= 0) {
            taskModel.setProperty(i, "busy", false)
        }
        if (!res.ok) {
            actionError = errorText(res.error, res.message)
            reload()
            return false
        }
        actionError = ""
        return true
    }

    function setDone(href, done) {
        const i = indexOfHref(href)
        if (i < 0) {
            return
        }
        taskModel.setProperty(i, "done", done)
        taskModel.setProperty(i, "busy", true)
        pendingOps += 1
        if (!done) {
            taskModel.setProperty(i, "status", String(cfg.newTaskStatus))
        }
        backendItem.run("complete", Object.assign(commonArgs(), {
            href: href,
            done: done,
            openStatus: String(cfg.newTaskStatus),
            advanceRecurring: cfg.advanceRecurring
        }), function (res) {
            if (finishOp(res, href)) {
                if (res.advanced) {
                    reload()
                } else {
                    settleTimer.restart()
                }
            }
        })
    }

    function addTask(summary, due, priority, parentUid, listHref) {
        const target = listHref || addTarget
        if (!target) {
            actionError = errorText("no_list", "")
            return
        }
        pendingOps += 1
        backendItem.run("add", Object.assign(commonArgs(), {
            list: target,
            summary: summary,
            status: String(cfg.newTaskStatus),
            due: due,
            priority: priority || 0,
            parent: parentUid || ""
        }), function (res) {
            pendingOps = Math.max(0, pendingOps - 1)
            if (!res.ok) {
                actionError = errorText(res.error, res.message)
                return
            }
            actionError = ""
            reload()
        })
    }

    function updateTask(href, fields) {
        const i = indexOfHref(href)
        if (i >= 0) {
            taskModel.setProperty(i, "busy", true)
        }
        pendingOps += 1
        backendItem.run("update", Object.assign(commonArgs(), { href: href, set: fields }), function (res) {
            if (finishOp(res, href)) {
                reload()
            }
        })
    }

    function deleteTask(href, etag) {
        const i = indexOfHref(href)
        if (i >= 0) {
            taskModel.setProperty(i, "busy", true)
        }
        pendingOps += 1
        backendItem.run("delete", Object.assign(commonArgs(), { href: href, etag: etag }), function (res) {
            if (finishOp(res, href)) {
                const j = indexOfHref(href)
                if (j >= 0) {
                    taskModel.remove(j)
                }
                reload()
            }
        })
    }

    // ------------------------------------------------------------ helpers

    function isoDate(d) {
        const m = d.getMonth() + 1
        const day = d.getDate()
        return d.getFullYear() + "-" + (m < 10 ? "0" : "") + m + "-" + (day < 10 ? "0" : "") + day
    }

    function parseIso(s) {
        const p = String(s).split("-")
        return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]))
    }

    function quickDue(kind) {
        const d = new Date()
        d.setHours(0, 0, 0, 0)
        switch (kind) {
        case "today": return { date: isoDate(d), time: "" }
        case "tomorrow": d.setDate(d.getDate() + 1); return { date: isoDate(d), time: "" }
        case "weekend": {
            // Saturday; on a weekend day: today
            const day = d.getDay()
            if (day !== 0 && day !== 6) {
                d.setDate(d.getDate() + (6 - day))
            }
            return { date: isoDate(d), time: "" }
        }
        case "nextweek": {
            const add = (8 - d.getDay()) % 7
            d.setDate(d.getDate() + (add === 0 ? 7 : add))
            return { date: isoDate(d), time: "" }
        }
        default: return null
        }
    }

    function dayDiff(iso) {
        const today = new Date()
        today.setHours(0, 0, 0, 0)
        return Math.round((parseIso(iso).getTime() - today.getTime()) / 86400000)
    }

    function formatDate(iso) {
        const d = parseIso(iso)
        const fmt = String(cfg.dateFormat).trim()
        if (fmt) {
            return Qt.formatDate(d, fmt)
        }
        const sameYear = d.getFullYear() === new Date().getFullYear()
        return Qt.formatDate(d, sameYear ? i18nc("date format of this year, Qt syntax", "ddd d MMM")
                                         : i18nc("date format of another year, Qt syntax", "d MMM yyyy"))
    }

    function dueLabel(dueDate, dueTime, done) {
        if (!dueDate) {
            return ""
        }
        let text
        const diff = dayDiff(dueDate)
        if (cfg.relativeDates && !done) {
            if (diff === 0) {
                text = i18n("Today")
            } else if (diff === 1) {
                text = i18n("Tomorrow")
            } else if (diff === -1) {
                text = i18n("Yesterday")
            } else if (diff < 0) {
                text = i18np("%1 day overdue", "%1 days overdue", -diff)
            } else if (diff < 7) {
                text = Qt.formatDate(parseIso(dueDate), "dddd")
            } else {
                text = formatDate(dueDate)
            }
        } else {
            text = formatDate(dueDate)
        }
        if (dueTime) {
            text = i18nc("due date and time", "%1, %2", text, dueTime)
        }
        return text
    }

    function sectionLabel(group) {
        switch (group) {
        case "overdue": return i18n("Overdue")
        case "today": return i18n("Today")
        case "tomorrow": return i18n("Tomorrow")
        case "week": return i18n("This week")
        case "later": return i18n("Later")
        case "nodate": return i18n("No due date")
        case "done": return i18n("Completed")
        default:
            if (group.indexOf("list:") === 0) {
                return group.substring(5)
            }
            return group
        }
    }

    // Colours are resolved where they are drawn (TaskDelegate, AddBar): only
    // there Kirigami.Theme carries the colour scheme of the popup or desktop.
    readonly property bool customColors: String(cfg.colorMode) === "custom"
    readonly property real tintAlpha: Math.max(0, Math.min(40, cfg.tintStrength)) / 100

    // "overdue", "today", "progress", "low" -> colour, in the caller's theme
    function toneColor(key, theme) {
        switch (key) {
        case "overdue": return customColors ? cfg.colorOverdue : theme.negativeTextColor
        case "today": return customColors ? cfg.colorToday : theme.neutralTextColor
        case "progress": return customColors ? cfg.colorProgress : theme.positiveTextColor
        case "low": return theme.disabledTextColor
        default: return "transparent"
        }
    }

    // Tone key for a due date, or "" for plain text. Kept quiet on purpose.
    function dueTone(section, done) {
        if (done) {
            return ""
        }
        if (section === "overdue" && cfg.highlightOverdue) {
            return "overdue"
        }
        if (section === "today" && cfg.highlightToday) {
            return "today"
        }
        return ""
    }

    function statusLabel(status) {
        switch (status) {
        case "IN-PROCESS": return i18nc("task status", "In progress")
        case "COMPLETED": return i18nc("task status", "Completed")
        case "CANCELLED": return i18nc("task status", "Cancelled")
        case "NEEDS-ACTION": return i18nc("task status", "Needs action")
        default: return i18nc("task status", "No status")
        }
    }

    function setStatus(href, status) {
        const i = indexOfHref(href)
        if (i >= 0) {
            taskModel.setProperty(i, "status", status)
            taskModel.setProperty(i, "done", status === "COMPLETED" || status === "CANCELLED")
        }
        updateTask(href, { status: status })
    }

    function priorityKey(p) {
        if (p >= 1 && p <= 4) {
            return "overdue"
        }
        if (p === 5) {
            return "today"
        }
        if (p >= 6) {
            return "low"
        }
        return ""
    }

    function errorText(code, message) {
        return texts.errorText(code, message)
    }

    function tooltipText() {
        if (!configured) {
            return i18n("Not set up yet")
        }
        if (errorCode && !loadedOnce) {
            return errorText(errorCode, errorMessage)
        }
        let lines = []
        if (counts.overdue > 0) {
            lines.push(i18np("%1 overdue", "%1 overdue", counts.overdue))
        }
        if (counts.today > 0) {
            lines.push(i18np("%1 due today", "%1 due today", counts.today))
        }
        lines.push(i18np("%1 open task", "%1 open tasks", counts.open))
        if (cfg.tooltipList) {
            let shown = 0
            for (let i = 0; i < taskModel.count && shown < 5; ++i) {
                const t = taskModel.get(i)
                if (!t.done && (t.section === "overdue" || t.section === "today")) {
                    lines.push("• " + t.summary)
                    shown++
                }
            }
        }
        return lines.join("\n")
    }

    // -------------------------------------------------------------- timers

    Timer {
        id: refreshTimer
        interval: Math.max(1, root.cfg.refreshMinutes) * 60000
        repeat: true
        running: root.configured
        onTriggered: root.reload()
    }

    Timer {
        id: settleTimer
        interval: Math.max(0, root.cfg.settleSeconds) * 1000 + 50
        onTriggered: root.reload()
    }

    Timer {
        id: configTimer
        interval: 600
        onTriggered: root.reload()
    }

    // A day change re-sorts "today", "tomorrow" etc.
    Timer {
        id: dayTimer
        property string day: isoDate(new Date())
        interval: 60000
        repeat: true
        running: true
        onTriggered: {
            const now = root.isoDate(new Date())
            if (now !== day) {
                day = now
                root.reload()
            } else {
                notifier.check()
            }
        }
    }

    Connections {
        target: Plasmoid.configuration
        function onValueChanged(key, value) {
            if (["lastSummaryDate", "notifiedKeys", "newTaskStatus", "newTaskDue"].indexOf(key) < 0) {
                configTimer.restart()
            }
        }
    }

    onExpandedChanged: () => {
        if (root.expanded && cfg.refreshOnOpen && configured && !loading
                && Date.now() / 1000 - fetchedAt > 60) {
            reload()
        }
    }

    // -------------------------------------------------------- notifications

    QtObject {
        id: notifier

        function send(title, text) {
            if (notificationLoader.item) {
                notificationLoader.item.notify(title, text)
            }
        }

        function check() {
            if (!root.loadedOnce) {
                return
            }
            const now = new Date()
            const today = root.isoDate(now)
            if (root.cfg.notifyDailySummary && String(root.cfg.lastSummaryDate) !== today
                    && now.getHours() >= root.cfg.dailySummaryHour
                    && (root.counts.today > 0 || root.counts.overdue > 0)) {
                root.cfg.lastSummaryDate = today
                let parts = []
                if (root.counts.today > 0) {
                    parts.push(i18np("%1 task due today", "%1 tasks due today", root.counts.today))
                }
                if (root.counts.overdue > 0) {
                    parts.push(i18np("%1 task overdue", "%1 tasks overdue", root.counts.overdue))
                }
                send(i18n("Tasks for today"), parts.join("\n"))
            }
            if (!root.cfg.notifyAtDueTime) {
                return
            }
            const nowTs = Math.floor(now.getTime() / 1000)
            let keys = root.cfg.notifiedKeys ? Array.from(root.cfg.notifiedKeys) : []
            let changed = false
            for (let i = 0; i < taskModel.count; ++i) {
                const t = taskModel.get(i)
                if (t.done || !t.hasDue || t.dueAllDay || !t.dueTime) {
                    continue
                }
                const key = t.uid + "@" + t.dueTs
                if (t.dueTs <= nowTs && nowTs - t.dueTs < 3600 && keys.indexOf(key) < 0) {
                    keys.push(key)
                    changed = true
                    send(i18n("Task due"), t.summary)
                }
            }
            if (changed) {
                root.cfg.notifiedKeys = keys.slice(-100)
            }
        }
    }

    // Separate file: if the notification QML module is missing, only
    // notifications are lost, the widget itself keeps working.
    Loader {
        id: notificationLoader
        source: "Notifier.qml"
    }

    Component.onCompleted: reload()
}
