// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Server")
        icon: "network-server"
        source: "config/ConfigServer.qml"
    }
    ConfigCategory {
        name: i18n("Display")
        icon: "view-list-details"
        source: "config/ConfigDisplay.qml"
    }
    ConfigCategory {
        name: i18n("Notes and journal")
        icon: "view-pim-notes"
        source: "config/ConfigNotes.qml"
    }
    ConfigCategory {
        name: i18n("Panel")
        icon: "preferences-desktop-icons"
        source: "config/ConfigPanel.qml"
    }
    ConfigCategory {
        name: i18n("Behavior")
        icon: "preferences-system"
        source: "config/ConfigBehavior.qml"
    }
    ConfigCategory {
        name: i18n("Help")
        icon: "help-about"
        source: "config/ConfigHelp.qml"
    }
}
