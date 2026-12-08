// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.notification

Item {
    id: notifier
    visible: false

    property Component template: Component {
        Notification {
            componentName: "plasma_workspace"
            eventId: "notification"
            iconName: "view-calendar-tasks"
            autoDelete: true
        }
    }

    function notify(title, text) {
        const n = template.createObject(notifier, { title: title, text: text })
        if (n) {
            n.sendEvent()
        }
    }
}
