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
    readonly property real placeholderHeight: placeholder.visible
        ? placeholder.implicitHeight + (full.header && full.header.visible ? full.header.implicitHeight : 0)
          + Kirigami.Units.gridUnit * 3
        : 0
    Layout.minimumWidth: Kirigami.Units.gridUnit * 14
    Layout.minimumHeight: Math.ceil(Math.max(Kirigami.Units.gridUnit * 12, placeholderHeight))
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredHeight: inPopup
        ? Math.round(Math.max(Kirigami.Units.gridUnit * 14, placeholderHeight,
                              Math.min(Kirigami.Units.gridUnit * 32, list.contentHeight + Kirigami.Units.gridUnit * 8)))
        : Math.max(Kirigami.Units.gridUnit * 28, placeholderHeight)

    collapseMarginsHint: true
    focus: true

    function openSettings() {
        Plasmoid.internalAction("configure").trigger()
    }

    header: PlasmaExtras.PlasmoidHeading {
        visible: root.cfg.showHeader
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                Layout.fillWidth: true
                level: 3
                text: String(root.cfg.title) || i18n("Tasks")
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            PlasmaComponents3.Label {
                visible: root.configured && root.loadedOnce
                text: root.counts.overdue > 0
                      ? i18n("%1 open · %2 overdue", root.counts.open, root.counts.overdue)
                      : i18np("%1 open", "%1 open", root.counts.open)
                color: root.counts.overdue > 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
                font: Kirigami.Theme.smallFont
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

        AddBar {
            id: addBar
            Layout.fillWidth: true
            visible: root.configured && root.cfg.showAddField && root.loadedOnce
        }

        Item {
            id: listArea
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
                                readonly property int n: root.counts.groups ? (root.counts.groups[sec.section] || 0) : 0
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
                iconName: root.configured ? "checkmark" : "view-calendar-tasks"
                text: root.configured ? i18n("Nothing to do") : i18n("Not set up yet")
                explanation: root.configured
                             ? (root.cfg.showAddField ? i18n("Type a new task into the field above.") : "")
                             : i18n("Enter your CalDAV server and user name in the settings.")
                helpfulAction: root.configured ? null : configureAction
            }

            Kirigami.Action {
                id: configureAction
                text: i18n("Settings…")
                icon.name: "configure"
                onTriggered: full.openSettings()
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

    Connections {
        target: root
        function onExpandedChanged() {
            if (root.expanded && addBar.visible) {
                addBar.focusInput()
            }
        }
    }
}
