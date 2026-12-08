// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Runs the Python helper. All user data travels as base64 encoded JSON, so
// nothing a user types can ever reach the shell.

import QtQuick
import org.kde.plasma.plasma5support as P5Support

QtObject {
    id: backend

    property string helperPath: {
        let p = decodeURIComponent(Qt.resolvedUrl("../code/caldav_tasks.py").toString())
        return p.replace(/^file:\/\//, "")
    }
    property int busyCount: 0
    readonly property bool busy: busyCount > 0
    property int counter: 0
    property var pending: ({})

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    // UTF-8 safe base64 (Qt.btoa is not reliable for non-Latin-1 text).
    function utf8(text) {
        const bytes = []
        for (const ch of String(text)) {
            const cp = ch.codePointAt(0)
            if (cp < 0x80) {
                bytes.push(cp)
            } else if (cp < 0x800) {
                bytes.push(0xC0 | (cp >> 6), 0x80 | (cp & 63))
            } else if (cp < 0x10000) {
                bytes.push(0xE0 | (cp >> 12), 0x80 | ((cp >> 6) & 63), 0x80 | (cp & 63))
            } else {
                bytes.push(0xF0 | (cp >> 18), 0x80 | ((cp >> 12) & 63), 0x80 | ((cp >> 6) & 63), 0x80 | (cp & 63))
            }
        }
        return bytes
    }

    function b64(text) {
        const bytes = utf8(text)
        const chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        let out = ""
        for (let i = 0; i < bytes.length; i += 3) {
            const has2 = i + 1 < bytes.length
            const has3 = i + 2 < bytes.length
            const n = (bytes[i] << 16) | ((has2 ? bytes[i + 1] : 0) << 8) | (has3 ? bytes[i + 2] : 0)
            out += chars[(n >> 18) & 63] + chars[(n >> 12) & 63]
            out += has2 ? chars[(n >> 6) & 63] : "="
            out += has3 ? chars[n & 63] : "="
        }
        return out
    }

    function run(command, args, callback) {
        counter += 1
        const payload = Object.assign({}, args || {})
        payload.request = String(counter) + "-" + Date.now()
        const line = "python3 " + shellQuote(helperPath) + " " + command + " " + shellQuote(b64(JSON.stringify(payload)))
        pending[line] = callback
        busyCount += 1
        backend.executable.connectSource(line)
    }

    readonly property P5Support.DataSource executable: P5Support.DataSource {
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            const callback = backend.pending[sourceName]
            delete backend.pending[sourceName]
            backend.executable.disconnectSource(sourceName)
            backend.busyCount = Math.max(0, backend.busyCount - 1)
            let result
            try {
                result = JSON.parse(data["stdout"])
            } catch (e) {
                const err = String(data["stderr"] || data["stdout"] || "").trim()
                result = {
                    ok: false,
                    error: err.indexOf("not found") >= 0 || data["exit code"] === 127 ? "python_missing" : "helper_output",
                    message: err.substring(0, 500)
                }
            }
            if (callback) {
                callback(result)
            }
        }
    }
}
