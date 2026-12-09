// SPDX-FileCopyrightText: 2026 Gerald Drißner
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Colour helpers for the small labels (categories, due dates). They take
// the colours of the theme as they are and only adjust how light a colour
// is drawn, so that text stays readable on any background: dark or light
// theme, a pale or a very strong accent colour.
.pragma library

// Contrast that text in the labels keeps at least. WCAG AA asks for 4.5:1;
// the labels are small, so they get a little more.
var minContrast = 6

function _channel(v) {
    return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
}

// Relative luminance after WCAG 2, 0 (black) to 1 (white).
function luminance(c) {
    var k = Qt.lighter(c, 1.0)
    return 0.2126 * _channel(k.r) + 0.7152 * _channel(k.g) + 0.0722 * _channel(k.b)
}

// Contrast ratio of two colours, 1 to 21.
function contrast(a, b) {
    var la = luminance(a)
    var lb = luminance(b)
    return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
}

// "amount" of "tone" laid over "base", as one solid colour.
function mix(base, tone, amount) {
    var b = Qt.lighter(base, 1.0)
    var t = Qt.lighter(tone, 1.0)
    var a = Math.max(0, Math.min(1, amount))
    return Qt.rgba(b.r + (t.r - b.r) * a, b.g + (t.g - b.g) * a, b.b + (t.b - b.b) * a, 1)
}

// "fg" as it is if it reads well on "bg"; otherwise the same hue made
// lighter (on a dark background) or darker (on a light one), only as far
// as needed to reach "ratio".
function readable(fg, bg, ratio) {
    var want = ratio || minContrast
    var f = Qt.lighter(fg, 1.0)
    if (contrast(f, bg) >= want) {
        return f
    }
    var up = contrast(Qt.rgba(1, 1, 1, 1), bg) >= contrast(Qt.rgba(0, 0, 0, 1), bg)
    var hue = f.hslHue < 0 ? 0 : f.hslHue
    var sat = f.hslHue < 0 ? 0 : f.hslSaturation
    var light = f.hslLightness
    for (var i = 0; i < 100; ++i) {
        light = up ? Math.min(1, light + 0.01) : Math.max(0, light - 0.01)
        var c = Qt.hsla(hue, sat, light, 1)
        if (contrast(c, bg) >= want || light <= 0 || light >= 1) {
            return c
        }
    }
    return up ? Qt.rgba(1, 1, 1, 1) : Qt.rgba(0, 0, 0, 1)
}

// ------------------------------------------------------ category colours
// Twelve hues, far enough apart to tell apart at a glance. A category
// always gets the same one, picked from its name (case and accents do not
// matter), so it looks the same on every computer and after every sync.
var categoryHues = [4, 24, 44, 90, 140, 168, 190, 210, 232, 262, 290, 322]

function fold(text) {
    return String(text || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().trim()
}

// FNV-1a, 32 bit
function _hash(text) {
    var h = 0x811c9dc5
    for (var i = 0; i < text.length; ++i) {
        h ^= text.charCodeAt(i)
        h = Math.imul(h, 0x01000193) >>> 0
    }
    return h >>> 0
}

// The automatic colour of a category. Muted on purpose: readable() and
// mix() turn it into text and background that suit the theme.
function autoTone(name) {
    var hue = categoryHues[_hash(fold(name)) % categoryHues.length]
    return Qt.hsla(hue / 360, 0.6, 0.5, 1)
}

// "#rrggbb" of any colour, for storing in the settings.
function hex(c) {
    var k = Qt.lighter(c, 1.0)
    function two(v) {
        var s = Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)
        return s.length < 2 ? "0" + s : s
    }
    return "#" + two(k.r) + two(k.g) + two(k.b)
}

// Own colours from the settings: JSON {"name": "#rrggbb"} -> {folded name: colour}.
// Anything that is not a plain colour is skipped.
function parseOwn(text) {
    var out = {}
    var raw
    try {
        raw = JSON.parse(String(text || "").trim() || "{}")
    } catch (e) {
        return out
    }
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
        return out
    }
    for (var name in raw) {
        var c = String(raw[name])
        if (fold(name) !== "" && /^#[0-9a-fA-F]{6}$/.test(c)) {
            out[fold(name)] = c
        }
    }
    return out
}
