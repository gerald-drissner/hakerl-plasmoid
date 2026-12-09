// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Translated messages for the error codes of the helper.

import QtQuick

QtObject {
    readonly property string appName: "Hakerl"
    readonly property string version: "1.4.0"
    readonly property string website: "https://drissner.media"
    readonly property string projectUrl: "https://github.com/gerald-drissner/hakerl-plasmoid"

    function errorText(code, message) {
        switch (code) {
        case "not_configured": return i18n("Enter the server address and your user name in the settings.")
        case "no_url": return i18n("No server address set.")
        case "bad_url": return i18n("The server address is not valid.")
        case "no_user": return i18n("No user name set.")
        case "no_password": return i18n("No password stored yet. Open the settings and store it in KWallet.")
        case "wallet_unavailable": return i18n("KWallet is not available.")
        case "wallet_denied": return i18n("Access to KWallet was denied.")
        case "wallet_write_failed": return i18n("The password could not be stored in KWallet.")
        case "kdialog_missing": return i18n("kdialog is missing. Please install it.")
        case "cancelled": return i18n("Cancelled.")
        case "auth_failed": return i18n("Login failed. Check the user name and the stored password.")
        case "forbidden": return i18n("The server refused access.")
        case "not_found": return i18n("Not found on the server. It may have been deleted elsewhere.")
        case "conflict": return i18n("The task was changed elsewhere at the same time. Please try again.")
        case "tls": return i18n("Secure connection failed (certificate): %1", message)
        case "dns": return i18n("Server name not found.")
        case "timeout": return i18n("The server did not answer in time.")
        case "network": return i18n("No connection to the server.")
        case "redirect_other_host": return i18n("The server redirected to another host. Stopped for safety.")
        case "too_many_redirects": return i18n("Too many redirects.")
        case "no_principal":
        case "no_calendar_home": return i18n("No CalDAV account found at this address.")
        case "server": return i18n("Server error (%1).", message)
        case "http": return i18n("Unexpected answer from the server (%1).", message)
        case "bad_response": return i18n("The server sent an answer that could not be read.")
        case "no_list": return i18n("There is no writable task list.")
        case "no_summary": return i18n("The task needs a title.")
        case "bad_date": return i18n("The date is not valid.")
        case "no_journal_list": return i18n("There is no writable list for notes and journal entries.")
        case "no_text": return i18n("A note needs a title or some text.")
        case "no_vtodo": return i18n("This entry is not a task.")
        case "no_vjournal": return i18n("This entry is not a note or journal entry.")
        case "python_missing": return i18n("Python 3 is missing. Please install the package python3.")
        case "helper_output": return i18n("The helper program failed: %1", message)
        default: return message ? i18n("Error: %1", message) : i18n("Unknown error (%1).", code)
        }
    }
}
