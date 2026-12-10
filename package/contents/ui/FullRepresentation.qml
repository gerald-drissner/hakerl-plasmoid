// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    // In the panel popup the height follows the content, on the desktop the
    // user decides by resizing the widget.
    readonly property bool inPopup: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                                    || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    // Height the empty-state message needs (icon, heading, text, button) plus header and margins,
    // so its button is never cut off, neither in the popup nor on a small desktop widget.
    // Before setup there is only the task view with its "Not set up yet" message.
    readonly property bool tasksView: root.currentView === "tasks" || !root.configured
    readonly property real emptyMessageHeight: placeholder.visible ? placeholder.implicitHeight
                                             : entryView.emptyVisible ? entryView.emptyHeight : 0
    readonly property real placeholderHeight: emptyMessageHeight > 0
        ? emptyMessageHeight + (full.header && full.header.visible ? full.header.implicitHeight : 0)
          + (viewTabs.visible ? viewTabs.implicitHeight : 0) + Kirigami.Units.gridUnit * 3
        : 0
    readonly property real activeContentHeight: tasksView ? list.contentHeight : entryView.listContentHeight
    Layout.minimumWidth: root.narrowestWidth
    Layout.minimumHeight: Math.ceil(Math.max(Kirigami.Units.gridUnit * 12, placeholderHeight))
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredHeight: inPopup
        ? Math.round(Math.max(Kirigami.Units.gridUnit * 14, placeholderHeight,
                              Math.min(Kirigami.Units.gridUnit * 32, activeContentHeight + Kirigami.Units.gridUnit * 8)))
        : Math.max(Kirigami.Units.gridUnit * 28, placeholderHeight)

    collapseMarginsHint: true
    focus: true

    // Setting "own panel" on the desktop: Plasma draws no frame, the widget
    // draws its own panel with the chosen opacity and keeps its content off
    // the rounded edges. Never in a popup (panel, or a desktop widget too
    // small for the full list).
    readonly property bool ownPanel: root.ownBackground && !inPopup
        && Plasmoid.formFactor === PlasmaCore.Types.Planar
        && !(Window.window instanceof PlasmaCore.AppletPopup)
        && !(Window.window instanceof PlasmaCore.Dialog)
    readonly property real panelPadding: Kirigami.Units.largeSpacing

    background: Rectangle {
        visible: full.ownPanel
        radius: Kirigami.Units.smallSpacing * 1.5
        color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                       Kirigami.Theme.backgroundColor.b, root.ownBackgroundOpacity)
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                              Kirigami.Theme.textColor.b, 0.15 * root.ownBackgroundOpacity)
    }

    // Only while ownPanel; afterwards the bindings of Representation and
    // PlasmoidHeading come back unchanged.
    Binding {
        target: full; property: "leftPadding"; value: full.panelPadding
        when: full.ownPanel; restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: full; property: "rightPadding"; value: full.panelPadding
        when: full.ownPanel; restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: full; property: "bottomPadding"; value: full.panelPadding
        when: full.ownPanel; restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: full; property: "topPadding"
        value: heading.visible ? 0 : full.panelPadding
        when: full.ownPanel; restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: heading; property: "leftPadding"; value: full.panelPadding
        when: full.ownPanel; restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: heading; property: "rightPadding"; value: full.panelPadding
        when: full.ownPanel; restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: heading; property: "topPadding"; value: full.panelPadding
        when: full.ownPanel; restoreMode: Binding.RestoreBindingOrValue
    }
    // The heading band reaches past the widget edges to meet Plasma's frame;
    // without that frame it would stick out of the own panel.
    Binding {
        target: heading.background; property: "visible"; value: false
        when: full.ownPanel; restoreMode: Binding.RestoreBindingOrValue
    }

    function openSettings() {
        Plasmoid.internalAction("configure").trigger()
    }

    header: PlasmaExtras.PlasmoidHeading {
        id: heading
        visible: root.cfg.showHeader
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                Layout.fillWidth: true
                // keeps a few letters when the widget is very narrow; the count gives way first
                Layout.minimumWidth: Math.min(implicitWidth, Kirigami.Units.gridUnit * 4)
                level: 3
                text: root.displayTitle
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            PlasmaComponents3.Label {
                Layout.minimumWidth: 0
                Layout.maximumWidth: implicitWidth
                elide: Text.ElideRight
                visible: root.configured && root.loadedOnce
                text: {
                    if (root.searching) {
                        const view = root.tasksView ? "tasks" : root.currentView
                        return i18nc("search hits, e.g. 12 of 340", "%1 of %2",
                                     root.matchCounts[view] || 0, root.allRowsOf(view).length)
                    }
                    switch (root.currentView) {
                    case "notes": return i18np("%1 note", "%1 notes", root.counts.notes || 0)
                    case "journal": return i18np("%1 entry", "%1 entries", root.counts.journal || 0)
                    default:
                        return root.counts.overdue > 0
                               ? i18n("%1 open · %2 overdue", root.counts.open, root.counts.overdue)
                               : i18np("%1 open", "%1 open", root.counts.open)
                    }
                }
                color: full.tasksView && root.counts.overdue > 0 && !root.searching ? Kirigami.Theme.negativeTextColor
                                                                                    : Kirigami.Theme.disabledTextColor
                font: Kirigami.Theme.smallFont
            }
            PlasmaComponents3.ToolButton {
                icon.name: "search"
                visible: root.cfg.showSearch && root.configured && root.loadedOnce
                checked: root.searchOpen
                onClicked: root.searchOpen = !root.searchOpen
                QQC2.ToolTip.text: root.searchOpen ? i18n("Close search") : i18n("Search (Ctrl+F)")
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: i18n("Search")
            }
            PlasmaComponents3.ToolButton {
                icon.name: "view-refresh"
                enabled: root.configured && !root.loading
                onClicked: root.reload(true)
                QQC2.ToolTip.text: i18n("Refresh")
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: i18n("Refresh")
                PlasmaComponents3.BusyIndicator {
                    anchors.fill: parent
                    visible: root.loading
                    running: visible
                }
            }
            PlasmaComponents3.ToolButton {
                icon.name: "configure"
                visible: !(Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentDrawsPlasmoidHeading)
                onClicked: full.openSettings()
                QQC2.ToolTip.text: i18n("Settings")
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: i18n("Settings")
            }
        }
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: root.stale ? Kirigami.MessageType.Warning : Kirigami.MessageType.Error
            visible: root.configured && root.errorCode !== "" && root.errorCode !== "not_configured"
            text: root.stale
                  ? i18n("Offline view. %1", root.errorText(root.errorCode, root.errorMessage))
                  : root.errorText(root.errorCode, root.errorMessage)
            actions: [
                Kirigami.Action {
                    visible: ["no_password", "auth_failed", "wallet_denied"].indexOf(root.errorCode) >= 0
                    text: i18n("Settings")
                    icon.name: "configure"
                    onTriggered: full.openSettings()
                },
                Kirigami.Action {
                    text: i18n("Retry")
                    icon.name: "view-refresh"
                    onTriggered: root.reload(true)
                }
            ]
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: Kirigami.MessageType.Error
            visible: root.actionError !== ""
            text: root.actionError
            showCloseButton: true
            onVisibleChanged: {
                if (!visible && root.actionError !== "") {
                    root.actionError = ""
                    visible = Qt.binding(() => root.actionError !== "")
                }
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: Kirigami.MessageType.Warning
            visible: root.listErrors.length > 0
            text: i18np("One list could not be loaded.", "%1 lists could not be loaded.", root.listErrors.length)
        }

        // Only when notes or journal are switched on in the settings.
        PlasmaComponents3.TabBar {
            id: viewTabs
            Layout.fillWidth: true
            visible: root.configured && root.views.length > 1
            currentIndex: Math.max(0, root.views.indexOf(root.currentView))

            // Narrow widget: first the symbols go, then the words; with symbols
            // only, the name shows as tooltip. The widths come from invisible
            // copies of the buttons (tabProbes), so the Plasma style, the icon
            // size, the font and the scaling are all measured, not guessed.
            readonly property real slot: ((parent ? parent.width : width) - leftPadding - rightPadding
                                          - spacing * Math.max(0, tabRepeater.count - 1))
                                         / Math.max(1, tabRepeater.count)
            readonly property real needFull: tabProbes.widest("fullWidth")
            readonly property real needText: tabProbes.widest("textWidth")
            readonly property int tabDisplay: needFull <= slot ? QQC2.AbstractButton.TextBesideIcon
                                            : needText <= slot ? QQC2.AbstractButton.TextOnly
                                            : QQC2.AbstractButton.IconOnly

            Repeater {
                id: tabRepeater
                model: root.views
                PlasmaComponents3.TabButton {
                    id: tab
                    required property string modelData
                    text: root.viewLabel(modelData)
                    icon.name: root.viewIcon(modelData)
                    display: viewTabs.tabDisplay
                    onClicked: root.showView(modelData)

                    QQC2.ToolTip.text: tab.text
                    QQC2.ToolTip.visible: tab.display === QQC2.AbstractButton.IconOnly && tab.hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                    Accessible.name: tab.text
                }
            }
        }

        // Invisible copies of the tab buttons, one with symbol and word, one with
        // the word only. Their implicit widths are what the real tabs need.
        Item {
            id: tabProbes
            visible: false
            Layout.preferredWidth: 0
            Layout.preferredHeight: 0

            function widest(prop) {
                let most = 0
                for (let i = 0; i < probeRepeater.count; ++i) {
                    const probe = probeRepeater.itemAt(i)
                    if (probe) {
                        most = Math.max(most, probe[prop])
                    }
                }
                return most
            }

            Repeater {
                id: probeRepeater
                model: root.views
                Item {
                    id: probe
                    required property string modelData
                    readonly property real fullWidth: Math.ceil(withIcon.implicitWidth) + 1
                    readonly property real textWidth: Math.ceil(textOnly.implicitWidth) + 1
                    PlasmaComponents3.TabButton {
                        id: withIcon
                        text: root.viewLabel(probe.modelData)
                        icon.name: root.viewIcon(probe.modelData)
                        display: QQC2.AbstractButton.TextBesideIcon
                    }
                    PlasmaComponents3.TabButton {
                        id: textOnly
                        text: root.viewLabel(probe.modelData)
                        display: QQC2.AbstractButton.TextOnly
                    }
                }
            }
        }

        SearchBar {
            id: searchBar
            Layout.fillWidth: true
            visible: root.searchOpen && root.configured
            onMoveToList: {
                if (full.tasksView) {
                    list.forceActiveFocus()
                } else {
                    entryView.focusList()
                }
            }
        }

        AddBar {
            id: addBar
            Layout.fillWidth: true
            visible: full.tasksView && root.configured && root.cfg.showAddField && root.loadedOnce
        }

        EntryView {
            id: entryView
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !full.tasksView
            kind: root.currentView === "journal" ? "journal" : "notes"
        }

        Item {
            id: listArea
            visible: full.tasksView
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: placeholder.visible ? placeholder.implicitHeight + Kirigami.Units.largeSpacing * 2 : 0

            PlasmaComponents3.ScrollView {
                id: scroll
                anchors.fill: parent
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
                contentWidth: availableWidth

                ListView {
                    id: list
                    model: root.tasksModel
                    clip: true
                    spacing: root.cfg.compactRows ? 0 : 1
                    reuseItems: false
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationEnabled: true

                    delegate: TaskDelegate {}

                    section.property: "group"
                    section.criteria: ViewSection.FullString
                    section.delegate: Item {
                        id: sec
                        required property string section
                        width: ListView.view ? ListView.view.width : 0
                        height: sec.section !== "" ? sectionLabel.implicitHeight + Kirigami.Units.smallSpacing * 2 : 0
                        visible: sec.section !== ""
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Kirigami.Units.smallSpacing
                            anchors.rightMargin: Kirigami.Units.smallSpacing
                            PlasmaComponents3.Label {
                                id: sectionLabel
                                text: root.sectionLabel(sec.section)
                                font.weight: Font.DemiBold
                                font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05
                                font.letterSpacing: 0.4
                                color: Kirigami.Theme.textColor
                                opacity: sec.section === "done" ? 0.5 : 0.75
                            }
                            PlasmaComponents3.Label {
                                readonly property int n: root.searching ? (root.shownGroups[sec.section] || 0)
                                                         : root.counts.groups ? (root.counts.groups[sec.section] || 0) : 0
                                visible: n > 0
                                text: String(n)
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                color: Kirigami.Theme.disabledTextColor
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

            // Outside the list on purpose: inside the ListView it was centred on the list's content and
            // clipped with it, which cut off the settings button on first start.
            PlasmaExtras.PlaceholderMessage {
                id: placeholder
                anchors.centerIn: parent
                width: Math.min(parent.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 20)
                visible: list.count === 0 && (!root.configured || root.loadedOnce)
                iconName: !root.configured ? "view-calendar-tasks" : root.searching ? "search" : "checkmark"
                text: !root.configured ? i18n("Not set up yet") : root.searching ? i18n("Nothing found") : i18n("Nothing to do")
                explanation: !root.configured ? i18n("Enter your CalDAV server and user name in the settings.")
                             : root.searching ? i18n("Try other words or fewer categories.")
                             : (root.cfg.showAddField ? i18n("Type a new task into the field above.") : "")
                helpfulAction: root.configured ? null : configureAction
            }

            Kirigami.Action {
                id: configureAction
                text: i18n("Settings…")
                icon.name: "configure"
                onTriggered: full.openSettings()
            }

            // Sees every press but lets it through, so rows, buttons and scrolling work
            // as before. A press on empty space or on a group heading closes the open row.
            MouseArea {
                id: taskPressWatch
                anchors.fill: parent
                z: 1
                acceptedButtons: Qt.LeftButton
                onPressed: mouse => {
                    mouse.accepted = false
                    if (root.besideRows(list, taskPressWatch, Qt.point(mouse.x, mouse.y),
                                        scroll.QQC2.ScrollBar.vertical)) {
                        root.pressedBeside(taskPressWatch)
                    }
                }
            }
        }

        RowLayout {
            id: footerRow
            Layout.fillWidth: true
            visible: root.cfg.showFooter && root.configured && (root.fetchedAt > 0 || root.errorCode !== "")
            spacing: Kirigami.Units.smallSpacing

            readonly property string syncState: root.errorCode !== "" && !root.stale ? "error"
                                              : root.stale ? "stale"
                                              : (root.loading || root.pendingOps > 0) ? "busy" : "ok"
            property real now: Date.now()

            Timer {
                interval: 2000
                repeat: true
                running: footerRow.visible && (root.expanded || !full.inPopup)
                triggeredOnStart: true
                onTriggered: footerRow.now = Date.now()
            }

            Item {
                Layout.fillWidth: true
            }

            PlasmaComponents3.Label {
                Layout.maximumWidth: full.width - Kirigami.Units.gridUnit * 2
                text: {
                    if (root.fetchedAt <= 0) {
                        return ""
                    }
                    const stamp = new Date(root.fetchedAt * 1000).toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                    let t = root.stale ? i18n("Last synced %1 (offline)", stamp) : i18n("Synced %1", stamp)
                    if (root.pendingOps > 0) {
                        t += " · " + i18n("saving…")
                    }
                    return t
                }
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideLeft
            }

            SyncIndicator {
                Layout.alignment: Qt.AlignVCenter
                syncState: footerRow.syncState
                progress: root.lastSyncMs > 0
                          ? (footerRow.now - root.lastSyncMs) / (Math.max(1, root.cfg.refreshMinutes) * 60000) : 0
                tooltip: {
                    switch (footerRow.syncState) {
                    case "error": return root.errorText(root.errorCode, root.errorMessage)
                    case "stale": return i18n("Offline view. %1", root.errorText(root.errorCode, root.errorMessage))
                    case "busy": return i18n("Syncing…")
                    default: {
                        const left = Math.max(0, Math.ceil((root.lastSyncMs + Math.max(1, root.cfg.refreshMinutes) * 60000
                                                            - footerRow.now) / 60000))
                        return left <= 1 ? i18n("Everything synced. Next sync in under a minute. Click to sync now.")
                                         : i18np("Everything synced. Next sync in about %1 minute. Click to sync now.",
                                                 "Everything synced. Next sync in about %1 minutes. Click to sync now.", left)
                    }
                    }
                }
                onClicked: root.reload(true)
            }
        }
    }

    // Esc closes the open row first. With no row open it goes on to Plasma,
    // which closes the popup as before.
    Keys.onEscapePressed: event => {
        event.accepted = root.collapseRow()
    }

    // Ctrl+F opens the search; works wherever the focus is inside the widget.
    Keys.onPressed: event => {
        if (event.matches(StandardKey.Find) && root.cfg.showSearch && root.configured) {
            root.openSearch()
            searchBar.focusField()
            event.accepted = true
        }
    }

    Connections {
        target: root
        function onSearchOpenChanged() {
            if (root.searchOpen) {
                Qt.callLater(searchBar.focusField)
            }
        }
        function onExpandedChanged() {
            if (!root.expanded) {
                // A popup that opens again starts with the full list and no open row.
                if (full.inPopup) {
                    root.closeSearch()
                    root.collapseRow()
                }
                return
            }
            if (searchBar.visible) {
                searchBar.focusField()
            } else if (addBar.visible) {
                addBar.focusInput()
            } else if (entryView.visible) {
                entryView.focusInput()
            }
        }
    }
}
