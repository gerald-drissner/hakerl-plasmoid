// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Search for the shown area: a field for words, a menu with the categories of
// this area, and the chosen categories as small buttons that remove them again.

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: bar
    spacing: Kirigami.Units.smallSpacing

    // categories of the shown area, read when the menu opens
    property var menuCategories: []

    function focusField() {
        field.forceActiveFocus()
        field.selectAll()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        PlasmaExtras.SearchField {
            id: field
            Layout.fillWidth: true
            // Ctrl+F is handled by the widget itself, so it does not reach
            // into other widgets on the desktop.
            focusSequence: ""
            text: root.searchText
            onTextChanged: root.searchText = text
            Keys.onEscapePressed: event => {
                if (text !== "") {
                    root.searchText = ""
                } else {
                    root.closeSearch()
                }
                event.accepted = true
            }
            Keys.onDownPressed: event => {
                bar.moveToList()
                event.accepted = true
            }
        }

        PlasmaComponents3.ToolButton {
            id: catButton
            icon.name: "tag"
            // shown pressed while categories are chosen
            checked: root.searchCategories.length > 0
            enabled: root.categoriesOf(root.currentView).length > 0
            onClicked: {
                bar.menuCategories = root.categoriesOf(root.currentView)
                catMenu.popup(catButton, 0, catButton.height)
            }
            QQC2.ToolTip.text: enabled ? i18n("Categories") : i18n("No categories in this list")
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            Accessible.name: i18n("Categories")
        }
    }

    // chosen categories; a click removes one
    Flow {
        Layout.fillWidth: true
        visible: root.searchCategories.length > 0
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: root.searchCategories
            PlasmaComponents3.ToolButton {
                required property string modelData
                text: modelData
                icon.name: "edit-clear"
                font: Kirigami.Theme.smallFont
                onClicked: root.removeSearchCategory(modelData)
                QQC2.ToolTip.text: i18n("Remove “%1” from the search", modelData)
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                Accessible.name: QQC2.ToolTip.text
            }
        }
    }

    signal moveToList()

    PlasmaComponents3.Menu {
        id: catMenu
        Instantiator {
            model: bar.menuCategories
            delegate: PlasmaComponents3.MenuItem {
                required property var modelData
                text: i18nc("category name and how many entries have it", "%1 (%2)", modelData.name, modelData.count)
                checkable: true
                checked: root.searchCategories.some(c => root.fold(c) === root.fold(modelData.name))
                onTriggered: root.toggleSearchCategory(modelData.name)
            }
            onObjectAdded: (index, object) => catMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => catMenu.removeItem(object)
        }
    }
}
