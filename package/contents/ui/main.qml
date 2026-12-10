// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "Colors.js" as Colors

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
        if (!tasksOn) {
            return 0
        }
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

    // ------------------------------------------- tasks, notes and journal
    // Three areas, each can be switched off; at least one stays on, and if
    // the settings say none, the tasks are shown. Notes and journal entries
    // are VJOURNAL entries as jtx Board writes them: without a date a note,
    // with a date a journal entry.
    readonly property bool notesOn: !!cfg.showNotes
    readonly property bool journalOn: !!cfg.showJournal
    readonly property bool tasksOn: !!cfg.showTasks || (!notesOn && !journalOn)
    // Read straight from the settings, so a half updated state never yields an empty list.
    readonly property var views: {
        const notes = !!cfg.showNotes
        const journal = !!cfg.showJournal
        const tasks = !!cfg.showTasks || (!notes && !journal)
        return (tasks ? ["tasks"] : []).concat(notes ? ["notes"] : []).concat(journal ? ["journal"] : [])
    }
    readonly property string currentView: views.indexOf(String(cfg.lastView)) >= 0 ? String(cfg.lastView)
                                                                                  : (views[0] || "tasks")
    // Without an own title: the name of the only area, or Hakerl for several.
    readonly property string displayTitle: String(cfg.title).trim()
                                           || (views.length === 1 ? viewLabel(views[0]) : "Hakerl")
    property var journalLists: []
    readonly property var selectedJournalLists: cfg.selectedJournalLists ? Array.from(cfg.selectedJournalLists) : []
    readonly property var writableJournalLists: journalLists.filter(l => l.writable !== false
                                                                    && (selectedJournalLists.length === 0
                                                                        || selectedJournalLists.indexOf(l.href) >= 0))
    readonly property string entryTarget: {
        const wanted = String(cfg.defaultJournalList)
        if (wanted && writableJournalLists.some(l => l.href === wanted)) {
            return wanted
        }
        return writableJournalLists.length > 0 ? writableJournalLists[0].href : ""
    }

    ListModel {
        id: noteModel
    }
    ListModel {
        id: journalModel
    }
    property alias notesModel: noteModel
    property alias journalEntriesModel: journalModel

    // -------------------------------------------------------------- search
    // The three models show what the search lets through; all rows of the
    // last sync stay in allTasks, allNotes and allJournal. Tooltip and
    // notifications read those, so an open search never hides a due task.
    // Every word has to appear in title, text or categories, case and
    // accents do not matter; every chosen category has to be set. The
    // journal is searched as a whole, not only the last journalDays days.
    property var allTasks: []
    property var allNotes: []
    property var allJournal: []
    property bool searchOpen: false
    property string searchText: ""
    property var searchCategories: []
    readonly property var searchWords: fold(searchText).split(/\s+/).filter(w => w !== "")
    readonly property bool searching: searchOpen && (searchWords.length > 0 || searchCategories.length > 0)
    // rows per task group and hits per area, while searching
    property var shownGroups: ({})
    property var matchCounts: ({ tasks: 0, notes: 0, journal: 0 })
    // folded text and categories per href, built once per sync
    property var searchIndex: ({})

    onSearchWordsChanged: filterTimer.restart()
    onSearchCategoriesChanged: applyFilter()
    onSearchOpenChanged: {
        if (!searchOpen) {
            searchText = ""
            searchCategories = []
        }
        applyFilter()
    }

    Timer {
        id: filterTimer
        interval: 150
        onTriggered: root.applyFilter()
    }

    function fold(text) {
        return String(text || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
    }

    function categoryList(text) {
        const seen = []
        const out = []
        for (const part of String(text || "").split(",")) {
            const name = part.trim()
            if (name !== "" && seen.indexOf(fold(name)) < 0) {
                seen.push(fold(name))
                out.push(name)
            }
        }
        return out
    }

    function indexRows(rows) {
        for (const r of rows) {
            searchIndex[r.href] = {
                text: fold(r.summary + "\n" + r.description + "\n" + r.categories),
                cats: categoryList(r.categories).map(c => fold(c))
            }
        }
    }

    function matchesSearch(row) {
        const idx = searchIndex[row.href]
        if (!idx) {
            return false
        }
        const cats = searchCategories.map(c => fold(c))
        return cats.every(c => idx.cats.indexOf(c) >= 0) && searchWords.every(w => idx.text.indexOf(w) >= 0)
    }

    function applyFilter() {
        filterTimer.stop()
        if (!searching) {
            fillModel(taskModel, allTasks)
            fillModel(noteModel, allNotes)
            fillModel(journalModel, allJournal.filter(e => e.recent))
            shownGroups = {}
            matchCounts = { tasks: 0, notes: 0, journal: 0 }
            return
        }
        // Tasks: the hits, plus their parent tasks in faint, so a subtask keeps its place.
        const byUid = {}
        for (const t of allTasks) {
            if (t.uid) {
                byUid[t.uid] = t
            }
        }
        const hits = {}
        const keep = {}
        let taskHits = 0
        for (const t of allTasks) {
            const hit = matchesSearch(t)
            if (!hit && t.href !== editingHref) {
                continue
            }
            taskHits += hit ? 1 : 0
            hits[t.href] = true
            keep[t.href] = true
            let parent = t.parentUid ? byUid[t.parentUid] : null
            for (let guard = 0; parent && !keep[parent.href] && guard < 50; ++guard) {
                keep[parent.href] = true
                parent = parent.parentUid ? byUid[parent.parentUid] : null
            }
        }
        const groups = {}
        const rows = []
        for (const t of allTasks) {
            if (keep[t.href]) {
                rows.push(Object.assign({}, t, { onlyContext: !hits[t.href] }))
                groups[t.group] = (groups[t.group] || 0) + 1
            }
        }
        // The entry being edited stays, whatever is typed into the search.
        const notes = allNotes.filter(e => matchesSearch(e) || e.href === editingHref)
        const journal = allJournal.filter(e => matchesSearch(e) || e.href === editingHref)
        fillModel(taskModel, rows)
        fillModel(noteModel, notes)
        fillModel(journalModel, journal)
        shownGroups = groups
        matchCounts = {
            tasks: taskHits,
            notes: notes.filter(e => e.href !== editingHref || matchesSearch(e)).length,
            journal: journal.filter(e => e.href !== editingHref || matchesSearch(e)).length
        }
    }

    function openSearch() {
        searchOpen = true
    }

    function closeSearch() {
        searchOpen = false
    }

    function addSearchCategory(name) {
        searchOpen = true
        if (!searchCategories.some(c => fold(c) === fold(name))) {
            searchCategories = searchCategories.concat([name])
        }
    }

    function removeSearchCategory(name) {
        searchCategories = searchCategories.filter(c => fold(c) !== fold(name))
    }

    function toggleSearchCategory(name) {
        if (searchCategories.some(c => fold(c) === fold(name))) {
            removeSearchCategory(name)
        } else {
            addSearchCategory(name)
        }
    }

    // All rows of one area, for totals and the category menu.
    function allRowsOf(view) {
        return view === "notes" ? allNotes : view === "journal" ? allJournal : allTasks
    }

    // Own category colours from the settings, by folded name.
    readonly property var categoryColorMap: Colors.parseOwn(cfg.categoryColorMap)

    // Colour of one category label, in the caller's theme: an own colour,
    // else the automatic colour of its name, else the accent of the theme.
    function categoryTone(name, theme) {
        const own = categoryColorMap[Colors.fold(name)]
        if (own) {
            return own
        }
        return String(cfg.categoryColors) === "accent" ? theme.highlightColor : Colors.autoTone(name)
    }

    // The settings offer the categories of the last sync for own colours.
    // Written only when the set changes.
    function rememberCategories(rows) {
        const found = {}
        for (const r of rows) {
            for (const name of categoryList(r.categories)) {
                const key = fold(name)
                if (!found[key]) {
                    found[key] = name
                }
            }
        }
        const names = Object.keys(found).map(k => found[k]).sort((a, b) => a.localeCompare(b))
        const old = cfg.seenCategories ? Array.from(cfg.seenCategories) : []
        if (names.join("\n") !== old.join("\n")) {
            cfg.seenCategories = names
        }
    }

    // [{ name, count }] of the categories used in one area, by name.
    function categoriesOf(view) {
        const found = {}
        for (const r of allRowsOf(view)) {
            for (const name of categoryList(r.categories)) {
                const key = fold(name)
                if (!found[key]) {
                    found[key] = { name: name, count: 0 }
                }
                found[key].count += 1
            }
        }
        return Object.keys(found).map(k => found[k])
            .sort((a, b) => a.name.localeCompare(b.name))
    }

    function showView(view) {
        if (views.indexOf(view) >= 0 && String(cfg.lastView) !== view) {
            cfg.lastView = view
        }
    }

    function viewLabel(view) {
        switch (view) {
        case "notes": return i18n("Notes")
        case "journal": return i18n("Journal")
        default: return i18n("Tasks")
        }
    }

    function viewIcon(view) {
        switch (view) {
        case "notes": return "view-pim-notes"
        case "journal": return "view-pim-journal"
        default: return "view-calendar-tasks"
        }
    }

    Plasmoid.icon: String(cfg.icon) || "view-calendar-tasks"

    // Background on the desktop. Plasma's own "Show/Hide background" button in
    // edit mode writes userBackgroundHints, which then wins over backgroundHints.
    // The setting and the button are kept in step in both directions, see
    // onBackgroundStyleChanged and adoptBackgroundStyle(). Same API from
    // Plasma 6.0 to 6.8.
    readonly property string backgroundStyle: String(cfg.backgroundStyle)
    readonly property bool ownBackground: backgroundStyle === "custom"
        && !(Plasmoid.effectiveBackgroundHints & (PlasmaCore.Types.StandardBackground
                                                  | PlasmaCore.Types.TranslucentBackground
                                                  | PlasmaCore.Types.ShadowBackground))
    readonly property real ownBackgroundOpacity: Math.max(0, Math.min(100, cfg.backgroundOpacity)) / 100
    Plasmoid.backgroundHints: backgroundHint(backgroundStyle) | PlasmaCore.Types.ConfigurableBackground

    toolTipMainText: displayTitle
    toolTipSubText: tooltipText()
    toolTipTextFormat: Text.PlainText

    // Narrower than this, the desktop widget becomes its symbol (a click opens
    // the list). Down to here the tabs fall back to symbols only and the field
    // for new entries puts its buttons in a second row. The same width is the
    // smallest the panel popup can be dragged to (FullRepresentation).
    readonly property real narrowestWidth: Kirigami.Units.gridUnit * 11
    switchWidth: narrowestWidth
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
            subtasks: String(cfg.subtasks),
            tasks: tasksOn,
            notes: notesOn,
            journal: journalOn,
            journalLists: selectedJournalLists,
            journalDays: cfg.journalDays,
            // older journal entries come along for the search, marked recent: false
            journalAll: journalOn,
            notesSort: String(cfg.notesSort)
        })
    }

    function finishEditing() {
        editingHref = ""
        if (reloadDeferred) {
            reloadDeferred = false
            reload()
        }
    }

    // Closes the open row with its buttons or its delete question. Not while
    // an entry is being edited: that ends only with Save or Cancel.
    function collapseRow() {
        if (expandedHref === "" || editingHref !== "") {
            return false
        }
        expandedHref = ""
        deleteHref = ""
        return true
    }

    // Is this point of `area` beside the rows of the list: empty space, a group
    // heading, the gap between two rows? Not over a row, not over the scroll bar.
    function besideRows(view, area, pos, scrollBar) {
        if (scrollBar && scrollBar.visible) {
            const onBar = area.mapToItem(scrollBar, pos.x, pos.y)
            if (onBar.x >= 0 && onBar.y >= 0 && onBar.x < scrollBar.width && onBar.y < scrollBar.height) {
                return false
            }
        }
        const inView = area.mapToItem(view, pos.x, pos.y)
        if (inView.x < 0 || inView.y < 0 || inView.x >= view.width || inView.y >= view.height) {
            return false
        }
        const inContent = area.mapToItem(view.contentItem, pos.x, pos.y)
        return view.itemAt(inContent.x, inContent.y) === null
    }

    // A press beside the rows closes the open row. A subtask being typed into
    // the open row keeps it open.
    function pressedBeside(area) {
        if (!typingInOpenRow(area.Window.activeFocusItem)) {
            collapseRow()
        }
    }

    function typingInOpenRow(item) {
        if (!item || item.readOnly || typeof item.text !== "string" || item.text.trim() === "") {
            return false
        }
        for (let p = item.parent; p; p = p.parent) {
            if (p.confirmingDelete !== undefined) {
                return p.expanded === true
            }
        }
        return false
    }

    function reload(force) {
        if (editingHref !== "" && !force) {
            // Do not throw away what the user is typing.
            reloadDeferred = true
            return
        }
        if (!configured) {
            allTasks = []
            allNotes = []
            allJournal = []
            searchIndex = {}
            taskModel.clear()
            noteModel.clear()
            journalModel.clear()
            counts = { open: 0, overdue: 0, today: 0, done: 0, notes: 0, journal: 0 }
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
                journalLists = res.journalLists || []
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

    // Updates in place when the order is the same: keeps scroll position and open details.
    function fillModel(model, items) {
        let sameOrder = items.length === model.count
        for (let i = 0; sameOrder && i < items.length; ++i) {
            sameOrder = model.get(i).href === items[i].href
        }
        if (sameOrder) {
            for (let i = 0; i < items.length; ++i) {
                model.set(i, items[i])
            }
        } else {
            model.clear()
            for (const item of items) {
                model.append(item)
            }
        }
    }

    function entryItems(rows) {
        return rows.map(e => ({
                href: e.href,
                etag: e.etag || "",
                uid: e.uid || "",
                kind: e.kind || "note",
                summary: e.summary || "",
                description: e.description || "",
                status: e.status || "",
                categories: e.categories || "",
                hasDate: !!e.date,
                date: e.date ? e.date.date : "",
                time: e.date ? e.date.time : "",
                section: e.section || "",
                listHref: e.list || "",
                listName: e.listName || "",
                listColor: e.listColor || "",
                recurring: !!e.recurring,
                recent: e.recent !== false,
                busy: false
            }))
    }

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
                onlyContext: false,
                busy: false
            }))
        const notes = entryItems(res.notes || [])
        const journal = entryItems(res.journal || [])
        searchIndex = {}
        indexRows(items)
        indexRows(notes)
        indexRows(journal)
        allTasks = items
        allNotes = notes
        allJournal = journal
        applyFilter()
        rememberCategories(items.concat(notes, journal))
        const hrefs = items.concat(notes, journal).map(it => it.href)
        if (expandedHref && hrefs.indexOf(expandedHref) < 0) {
            expandedHref = ""
        }
        if (deleteHref && hrefs.indexOf(deleteHref) < 0) {
            deleteHref = ""
        }
        if (editingHref && hrefs.indexOf(editingHref) < 0) {
            editingHref = ""
        }
        counts = res.counts || { open: 0, overdue: 0, today: 0, done: 0, notes: 0, journal: 0 }
    }

    // Changes a task row before the server answers, in the model and in allTasks.
    function patchTask(href, props) {
        const t = allTasks.find(x => x.href === href)
        if (t) {
            Object.assign(t, props)
        }
        const i = indexOfHref(href)
        if (i >= 0) {
            for (const key in props) {
                taskModel.setProperty(i, key, props[key])
            }
        }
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
        patchTask(href, { busy: false })
        if (!res.ok) {
            actionError = errorText(res.error, res.message)
            reload()
            return false
        }
        actionError = ""
        return true
    }

    function setDone(href, done) {
        if (indexOfHref(href) < 0) {
            return
        }
        patchTask(href, done ? { done: true, busy: true }
                             : { done: false, busy: true, status: String(cfg.newTaskStatus) })
        pendingOps += 1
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
        patchTask(href, { busy: true })
        pendingOps += 1
        backendItem.run("update", Object.assign(commonArgs(), { href: href, set: fields }), function (res) {
            if (finishOp(res, href)) {
                reload()
            }
        })
    }

    function deleteTask(href, etag) {
        patchTask(href, { busy: true })
        pendingOps += 1
        backendItem.run("delete", Object.assign(commonArgs(), { href: href, etag: etag }), function (res) {
            if (finishOp(res, href)) {
                allTasks = allTasks.filter(t => t.href !== href)
                const j = indexOfHref(href)
                if (j >= 0) {
                    taskModel.remove(j)
                }
                reload()
            }
        })
    }

    // Model and row of a note or journal entry.
    function findEntry(href) {
        for (const model of [noteModel, journalModel]) {
            for (let i = 0; i < model.count; ++i) {
                if (model.get(i).href === href) {
                    return { model: model, index: i }
                }
            }
        }
        return null
    }

    function setEntryBusy(href, busy) {
        const found = findEntry(href)
        if (found) {
            found.model.setProperty(found.index, "busy", busy)
        }
    }

    function entryError(res) {
        return errorText(res.error === "no_summary" ? "no_text" : res.error, res.message)
    }

    // kind: "note" or "journal"; date: { date, time } or null (journal: today)
    function addEntry(kind, summary, description, date, listHref) {
        const target = listHref || entryTarget
        if (!target) {
            actionError = errorText("no_journal_list", "")
            return
        }
        pendingOps += 1
        backendItem.run("entry-add", Object.assign(commonArgs(), {
            list: target,
            kind: kind,
            summary: summary || "",
            description: description || "",
            date: date || null
        }), function (res) {
            pendingOps = Math.max(0, pendingOps - 1)
            if (!res.ok) {
                actionError = entryError(res)
                return
            }
            actionError = ""
            reload()
        })
    }

    function updateEntry(href, fields) {
        setEntryBusy(href, true)
        pendingOps += 1
        backendItem.run("entry-update", Object.assign(commonArgs(), { href: href, set: fields }), function (res) {
            pendingOps = Math.max(0, pendingOps - 1)
            setEntryBusy(href, false)
            if (!res.ok) {
                actionError = entryError(res)
            } else {
                actionError = ""
            }
            reload()
        })
    }

    function deleteEntry(href, etag) {
        setEntryBusy(href, true)
        pendingOps += 1
        backendItem.run("delete", Object.assign(commonArgs(), { href: href, etag: etag }), function (res) {
            pendingOps = Math.max(0, pendingOps - 1)
            if (!res.ok) {
                setEntryBusy(href, false)
                actionError = errorText(res.error, res.message)
            } else {
                actionError = ""
                allNotes = allNotes.filter(e => e.href !== href)
                allJournal = allJournal.filter(e => e.href !== href)
                const found = findEntry(href)
                if (found) {
                    found.model.remove(found.index)
                }
            }
            reload()
        })
    }

    // "2026-12-09" -> "Today", "Yesterday", "Tuesday", or the date with weekday
    function journalDayLabel(iso) {
        if (!iso) {
            return i18n("No date")
        }
        const diff = dayDiff(iso)
        if (diff === 0) {
            return i18n("Today")
        }
        if (diff === -1) {
            return i18n("Yesterday")
        }
        if (diff === 1) {
            return i18n("Tomorrow")
        }
        const d = parseIso(iso)
        const fmt = String(cfg.dateFormat).trim()
        if (fmt) {
            return localDate(d, fmt)
        }
        if (diff < 0 && diff > -7) {
            return localDate(d, "dddd")
        }
        const sameYear = d.getFullYear() === new Date().getFullYear()
        return localDate(d, sameYear ? i18nc("journal day of this year, Qt syntax", "dddd, d MMMM")
                                         : i18nc("journal day of another year, Qt syntax", "dddd, d MMMM yyyy"))
    }

    // ------------------------------------------------------------ helpers

    // Qt.formatDate() formats with the C locale in Qt 6 (English day and month
    // names); toLocaleDateString() uses the language of the desktop.
    function localDate(d, fmt) {
        return d.toLocaleDateString(Qt.locale(), fmt)
    }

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
            return localDate(d, fmt)
        }
        const sameYear = d.getFullYear() === new Date().getFullYear()
        return localDate(d, sameYear ? i18nc("date format of this year, Qt syntax", "ddd d MMM")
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
                text = localDate(parseIso(dueDate), "dddd")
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
        patchTask(href, { status: status, done: status === "COMPLETED" || status === "CANCELLED" })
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

    // ---------------------------------------------------------- background

    function backgroundHint(style) {
        switch (style) {
        case "translucent": return PlasmaCore.Types.TranslucentBackground
        case "shadow": return PlasmaCore.Types.ShadowBackground
        case "custom":
        case "none": return PlasmaCore.Types.NoBackground
        default: return PlasmaCore.Types.StandardBackground
        }
    }

    // Same order as Plasma's applet container: translucent before standard.
    function backgroundStyleOf(hints) {
        if (hints & PlasmaCore.Types.TranslucentBackground) {
            return "translucent"
        }
        if (hints & PlasmaCore.Types.StandardBackground) {
            return "standard"
        }
        if (hints & PlasmaCore.Types.ShadowBackground) {
            return "shadow"
        }
        // Plasma knows no difference between "own panel" and "none".
        return backgroundStyle === "custom" ? "custom" : "none"
    }

    // The edit-mode button (or a choice saved with it earlier) decides what
    // Plasma shows; the setting follows, so the settings page tells the truth.
    function adoptBackgroundStyle() {
        const style = backgroundStyleOf(Plasmoid.effectiveBackgroundHints)
        if (style !== backgroundStyle) {
            cfg.backgroundStyle = style
        }
    }

    // The setting changed: Plasma has to show it even if the edit-mode button
    // was used before, otherwise its stored choice would keep winning.
    onBackgroundStyleChanged: {
        const wanted = backgroundHint(backgroundStyle)
        if ((Plasmoid.effectiveBackgroundHints & ~PlasmaCore.Types.ConfigurableBackground) !== wanted) {
            Plasmoid.userBackgroundHints = wanted
        }
    }

    Connections {
        target: Plasmoid
        function onUserBackgroundHintsChanged() {
            root.adoptBackgroundStyle()
        }
    }

    function tooltipText() {
        if (!configured) {
            return i18n("Not set up yet")
        }
        if (errorCode && !loadedOnce) {
            return errorText(errorCode, errorMessage)
        }
        let lines = []
        if (!tasksOn) {
            if (notesOn) {
                lines.push(i18np("%1 note", "%1 notes", counts.notes || 0))
            }
            if (journalOn) {
                lines.push(i18np("%1 journal entry", "%1 journal entries", counts.journal || 0))
            }
            return lines.join("\n")
        }
        if (counts.overdue > 0) {
            lines.push(i18np("%1 overdue", "%1 overdue", counts.overdue))
        }
        if (counts.today > 0) {
            lines.push(i18np("%1 due today", "%1 due today", counts.today))
        }
        lines.push(i18np("%1 open task", "%1 open tasks", counts.open))
        if (cfg.tooltipList) {
            let shown = 0
            for (let i = 0; i < allTasks.length && shown < 5; ++i) {
                const t = allTasks[i]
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
            if (key === "showSearch" && !value) {
                root.searchOpen = false
            }
            if (["lastSummaryDate", "notifiedKeys", "newTaskStatus", "newTaskDue",
                 "backgroundStyle", "backgroundOpacity", "lastView", "showSearch",
                 "categoryStyle", "categoryColors", "categoryColorMap", "seenCategories"].indexOf(key) < 0) {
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
            for (let i = 0; i < allTasks.length; ++i) {
                const t = allTasks[i]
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

    Component.onCompleted: {
        adoptBackgroundStyle()
        reload()
    }
}
