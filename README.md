<img src="docs/logo.svg" alt="Hakerl logo" width="96">

# Hakerl

*Hakerl* is Austrian for the little check mark ✔ you put next to something that is done.

A KDE Plasma 6 widget for your CalDAV tasks. It sits in the panel or on the desktop and does three things well: show your tasks, check them off, add new ones.

Works with any standards compliant CalDAV server: Baïkal, Radicale, Nextcloud, mailbox.org and others. No Akonadi, no PIM suite.

*Deutsch weiter unten.*

<p>
  <img src="docs/screenshots/list.png" alt="Task list grouped by due date, with status and list colours" width="420">
  <img src="docs/screenshots/edit.png" alt="A task opened for editing: title, notes, due date, status and priority" width="420">
</p>

<img src="docs/screenshots/help.png" alt="The help page in the widget settings" width="720">

## Features

- **Panel and desktop.** In the panel an icon with a number (overdue and due today, or all open tasks). On the desktop the full list.
- **Check off** with one click. Recurring tasks (daily, weekly, monthly, yearly, with interval) move to their next date instead.
- **Add tasks** with due date (today, tomorrow, weekend, next week, date picker with optional time), priority and target list.
- **Status** like jtx Board and Thunderbird: no status, needs action, in progress (with percent), completed, cancelled. Shown in the list, changed from the context menu or the editor.
- **Edit** title, notes, due date, priority and status. **Subtasks** are shown indented. **Delete** with confirmation.
- **Groups:** overdue, today, tomorrow, this week, later, no date. Or by list. Or none.
- **Several lists** from one account, each with its color.
- **Offline view:** the last known state stays visible when the server is out of reach.
- **Sync dot:** green when everything is synced, with a ring that fills up until the next sync. Orange offline, red error. Click to sync now.
- **Help page** in the settings: setup, server addresses, companion apps for Android, iOS, macOS and desktop.
- **Notifications** (optional): when a timed task is due, and a daily overview.
- Many settings: sorting, filters, completed tasks, date format, colours (from the colour scheme or your own, with adjustable tint), row size, text size, icon, badge.
- **Password in KWallet only.** It never appears in the widget settings or on a command line.
- English and German.

## Requirements

- KDE Plasma 6
- `python3` (standard library only)
- `kdialog` (to enter the password once)
- recommended: `python3-dbus` (talks to KWallet directly; without it `busctl` is used)

```bash
sudo apt install python3 kdialog python3-dbus          # Kubuntu, Debian, Ubuntu
sudo dnf install python3 kdialog python3-dbus          # Fedora
sudo pacman -S python kdialog python-dbus              # Arch, Manjaro
sudo zypper install python3 kdialog python3-dbus-python  # openSUSE
```

The **Server** page of the widget settings checks all of this and tells you what is missing.

## Install

From the KDE Store: *Add or manage widgets → Get new widgets → Download new Plasma widgets → "Hakerl"*.

From source:

```bash
git clone https://github.com/gerald-drissner/hakerl-plasmoid.git
cd hakerl-plasmoid
bash install.sh
```

Then right click on the panel or the desktop → *Add or manage widgets* → *Hakerl*.

After an update Plasma needs a restart to load the new version: `systemctl --user restart plasma-plasmashell`

## Setup

1. Open the widget settings → **Server**.
2. Enter the server address and your user name. The host name is usually enough (the widget follows `/.well-known/caldav`). If nothing is found, enter the full CalDAV address, for example `https://dav.example.com/dav.php/` for Baïkal or `https://cloud.example.com/remote.php/dav/` for Nextcloud.
3. Click **Store in KWallet…** and enter the password. Use an app password where your provider offers one.
4. Click **Test connection and load lists**, pick the lists you want and where new tasks should go.

## How it works

The QML front end calls a small Python program (`contents/code/caldav_tasks.py`) through the Plasma executable engine. All arguments travel as base64 encoded JSON, so nothing typed by the user reaches the shell. The program speaks CalDAV with Digest or Basic authentication, keeps TLS verification on by default, follows redirects only on the same host and changes a task with `If-Match`, so it never overwrites a change made at the same time on another device. Unknown properties, alarms and custom fields of a task stay untouched.

Cache: `~/.cache/caldav-tasks/` (task data for the offline view, readable only by you).

## Development

```bash
python3 tests/run_tests.py          # integration tests against a CalDAV server, see the file header
bash tools/build.sh                 # translations + dist/hakerl-<version>.plasmoid
python3 tools/gen_cfg_props.py      # after a change to main.xml: updates the cfg_ declarations of the config pages
python3 tools/demo_data.py --url URL --user NAME create   # demo lists "Work" and "Home" for screenshots
python3 tools/demo_data.py --url URL --user NAME remove   # removes exactly these two lists
```

Translations live in `po/`. `tools/build_po.py` extracts the strings, checks that the German translation is complete and compiles the `.mo` file.

## License

GPL-3.0-or-later. © 2026 Gerald Drißner

---

## Deutsch

**Hakerl** ist österreichisch für Häkchen. Ein Widget für KDE Plasma 6, das deine CalDAV-Aufgaben im Panel und auf dem Desktop zeigt. Ansehen, abhaken, neu anlegen. Mit Baïkal, Radicale, Nextcloud, mailbox.org und jedem anderen CalDAV-Server. Ohne Akonadi.

**Einrichten:** Einstellungen → Server → Adresse und Benutzername eintragen → *In KWallet speichern …* → *Verbindung testen und Listen laden*.

Das Passwort liegt nur in KWallet. Ist der Server nicht erreichbar, bleibt der letzte Stand sichtbar. Alles Weitere steht in den Einstellungen unter *Hilfe*.
