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
}
