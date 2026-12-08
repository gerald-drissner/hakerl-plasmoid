// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import ".."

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
            body: i18n("Everything stays on your CalDAV server, so every app that speaks CalDAV sees the same tasks:<ul><li><b>Android:</b> DAVx⁵ syncs the lists, jtx Board or Tasks.org shows them. All three are open source and on F-Droid.</li><li><b>iPhone, iPad, Mac:</b> add a CalDAV account in the system settings. The lists appear in Apple Reminders.</li><li><b>Linux and Windows:</b> Thunderbird shows the tasks in its task view. On Linux also Evolution, KOrganizer and Merkuro.</li><li><b>Web:</b> the web interface of your server, if it has one, for example Nextcloud Tasks.</li></ul>Notes and journals, for example from jtx Board, stay on the server. This widget shows tasks only.")
        }

        Section {
            title: i18n("What you need")
            body: i18n("Plasma 6, <b>python3</b> and <b>kdialog</b> (to enter the password). Recommended: <b>python3-dbus</b>. The <b>Server</b> page checks this for you and shows the install command for your system.<br>Kubuntu, Debian: <tt>sudo apt install python3 kdialog python3-dbus</tt>")
        }

        Section {
            title: i18n("Tips")
            body: i18n("<ul><li>Click a task to see the details and to edit it.</li><li>Right click a task: status, due date, priority, subtask, delete.</li><li>Middle click on the panel icon syncs at once.</li><li>The dot at the bottom: <b>green</b> everything is synced, the ring fills up until the next sync. <b>Orange</b> offline view, <b>red</b> error. Click it to sync now.</li><li>Recurring tasks move to their next date when you check them off.</li></ul>")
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
}
