#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Creates two demo task lists ("Work", "Home") on a CalDAV server, for screenshots.

    python3 tools/demo_data.py --url https://dav.example.com --user NAME create
    python3 tools/demo_data.py --url https://dav.example.com --user NAME remove

The password is taken from KWallet, like the widget does (store it in the widget
settings first). "remove" deletes only the two lists this script created.
"""
import argparse
import os
import sys
import uuid
from datetime import date, datetime, timedelta, timezone

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "package", "contents", "code"))
import caldav_tasks as ct  # noqa: E402

LISTS = {
    "hakerl-demo-work": ("Work", "#3DAEE9"),
    "hakerl-demo-home": ("Home", "#27AE60"),
}


def stamp():
    return datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")


def day(offset):
    return (date.today() + timedelta(days=offset)).strftime("%Y%m%d")


def local_time(offset, hh, mm):
    d = date.today() + timedelta(days=offset)
    local = datetime(d.year, d.month, d.day, hh, mm).astimezone()
    return local.astimezone(timezone.utc).strftime("%Y%m%dT%H%M%SZ")


def todo(summary, extra=(), uid=None):
    uid = uid or str(uuid.uuid4())
    lines = ["BEGIN:VCALENDAR", "VERSION:2.0", f"PRODID:{ct.PRODID}", "BEGIN:VTODO",
             f"UID:{uid}", f"DTSTAMP:{stamp()}", f"CREATED:{stamp()}", f"SUMMARY:{ct.esc_text(summary)}"]
    lines += list(extra)
    lines += ["END:VTODO", "END:VCALENDAR"]
    return uid, ("\r\n".join(ct.fold(l) for l in lines) + "\r\n").encode("utf-8")


def demo_tasks():
    work, home = [], []
    work.append(todo("Send the invoice to the publisher", [f"DUE;VALUE=DATE:{day(-2)}", "PRIORITY:1"]))
    work.append(todo("Call the editor about chapter 3", [f"DUE:{local_time(0, 15, 0)}", "STATUS:IN-PROCESS",
                                                         "PERCENT-COMPLETE:40",
                                                         "DESCRIPTION:Agree on the new structure"]))
    work.append(todo("Book the train to Vienna", [f"DUE;VALUE=DATE:{day(1)}", "PRIORITY:5"]))
    parent_uid, parent = todo("Prepare the interview", [f"DUE;VALUE=DATE:{day(3)}"])
    work.append((parent_uid, parent))
    work.append(todo("Research the background", [f"RELATED-TO;RELTYPE=PARENT:{parent_uid}"]))
    work.append(todo("Draft ten questions", [f"RELATED-TO;RELTYPE=PARENT:{parent_uid}"]))
    home.append(todo("Take out the recycling", [f"DUE;VALUE=DATE:{day(0)}", "RRULE:FREQ=WEEKLY"]))
    home.append(todo("Buy coffee beans", []))
    home.append(todo("Renew the library card", ["PRIORITY:9"]))
    home.append(todo("Water the plants", [f"DUE;VALUE=DATE:{day(0)}", "STATUS:COMPLETED",
                                          f"COMPLETED:{stamp()}", "PERCENT-COMPLETE:100"]))
    return {"hakerl-demo-work": work, "hakerl-demo-home": home}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--url", required=True)
    ap.add_argument("--user", required=True)
    ap.add_argument("--auth", default="auto")
    ap.add_argument("action", choices=["create", "remove"])
    a = ap.parse_args()
    try:
        dav = ct.make_dav({"url": a.url, "user": a.user, "auth": a.auth})
        home_set = ct.find_home(dav, ct.find_principal(dav))
        if not home_set.endswith("/"):
            home_set += "/"
        if a.action == "remove":
            for slug in LISTS:
                status, _h, data, _f = dav.request("DELETE", home_set + slug + "/")
                print(f"{slug}: {'removed' if status in (200, 204) else 'not there' if status == 404 else status}")
            return 0
        tasks = demo_tasks()
        for slug, (name, color) in LISTS.items():
            body = ('<?xml version="1.0" encoding="utf-8"?>'
                    '<c:mkcalendar xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav" '
                    'xmlns:a="http://apple.com/ns/ical/"><d:set><d:prop>'
                    f'<d:displayname>{name}</d:displayname><a:calendar-color>{color}</a:calendar-color>'
                    '<c:supported-calendar-component-set><c:comp name="VTODO"/></c:supported-calendar-component-set>'
                    '</d:prop></d:set></c:mkcalendar>').encode("utf-8")
            status, _h, data, _f = dav.request("MKCALENDAR", home_set + slug + "/", body)
            if status not in (200, 201):
                print(f"{slug}: could not create list (HTTP {status}). Already there? Run 'remove' first.")
                return 1
            for uid, ics in tasks[slug]:
                status, _h, data, _f = dav.request("PUT", f"{home_set}{slug}/{uid}.ics", ics,
                                                   headers={"Content-Type": "text/calendar; charset=utf-8",
                                                            "If-None-Match": "*"})
                dav.check(status, data, (200, 201, 204))
            print(f"{name}: {len(tasks[slug])} tasks")
        print("Done. Pick the lists \"Work\" and \"Home\" in the widget settings.")
        return 0
    except ct.Fail as exc:
        print(f"ERROR: {exc.code} {exc.message}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
