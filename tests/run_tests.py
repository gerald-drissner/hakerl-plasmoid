#!/usr/bin/env python3
"""Integration tests for caldav_tasks.py against a CalDAV test server.

The server needs a user "tester" with password "geheim" and two task lists named
"Aufgaben" and "Privat" (plus optionally an event-only calendar, which must be ignored).
  TEST_URL   server address (default http://127.0.0.1:8088/dav.php/, a local Baïkal via php -S)
  TEST_AUTH  auto | digest | basic
  TEST_DB    optional: SQLite file of a throwaway local Baïkal, cleared before the run
Never run this against a server with real data: it creates and deletes tasks."""
from pathlib import Path
import base64, json, os, subprocess, sys, sqlite3
HELPER = os.path.join(os.path.dirname(__file__), "..", "package", "contents", "code", "caldav_tasks.py")
URL = os.environ.get("TEST_URL", "http://127.0.0.1:8088/dav.php/")
ENV = dict(os.environ, CALDAV_TASKS_PASSWORD=os.environ.get("TEST_PW", "geheim"), XDG_CACHE_HOME="/tmp/ct-cache")
fails = 0
def call(cmd, **args):
    base = {"url": URL, "user": "tester", "auth": os.environ.get("TEST_AUTH", "auto")}
    base.update(args)
    out = subprocess.run([sys.executable, HELPER, cmd, base64.b64encode(json.dumps(base).encode()).decode()],
                         capture_output=True, text=True, env=ENV, timeout=60)
    try:
        return json.loads(out.stdout)
    except ValueError:
        print("NO JSON:", out.stdout, out.stderr); raise
def check(name, cond, detail=""):
    global fails
    print(("ok   " if cond else "FAIL ") + name + ("" if cond else f"  -> {detail}"))
    if not cond: fails += 1

# TEST_DB: SQLite file of a throwaway local Baïkal; its tasks are cleared first
if os.environ.get("TEST_DB"):
    with sqlite3.connect(os.environ["TEST_DB"]) as db:
        db.execute("DELETE FROM calendarobjects")
        db.execute("DELETE FROM calendarchanges")

r = call("lists"); check("lists ok", r["ok"], r)
names = [l["name"] for l in r.get("lists", [])]
check("only task lists", sorted(names) == ["Aufgaben", "Privat"], names)
auf = [l for l in r["lists"] if l["name"] == "Aufgaben"][0]
if "8088" in URL: check("color normalized", auf["color"] == "#FF0000", auf)
priv = [l for l in r["lists"] if l["name"] == "Privat"][0]

r = call("add", list=auf["href"], summary="Einkaufen; Milch, Brot \\ Test äöü ß " + "x"*80, due={"date": "2026-12-09", "time": ""}, priority=1)
check("add all-day", r["ok"], r); h1 = r.get("href")
r = call("add", list=auf["href"], summary="Termin mit Uhrzeit", due={"date": "2026-12-09", "time": "09:30"}, description="Zeile 1\nZeile 2")
check("add timed", r["ok"], r); h2 = r.get("href")
r = call("add", list=priv["href"], summary="Ohne Datum")
check("add undated", r["ok"], r); h3 = r.get("href")
r = call("add", list=auf["href"], summary="Überfällig", due={"date": "2020-01-01", "time": ""})
check("add overdue", r["ok"], r); h4 = r.get("href")
uid1 = None
r = call("tasks", sort="due", group="due")
check("tasks ok", r["ok"], r)
by = {t["summary"][:10]: t for t in r["tasks"]}
t1 = [t for t in r["tasks"] if t["summary"].startswith("Einkaufen")][0]
check("summary roundtrip", t1["summary"] == "Einkaufen; Milch, Brot \\ Test äöü ß " + "x"*80, repr(t1["summary"]))
check("due all-day", t1["due"]["allDay"] and t1["due"]["date"] == "2026-12-09", t1["due"])
check("priority", t1["priority"] == 1, t1["priority"])
t2 = [t for t in r["tasks"] if t["summary"] == "Termin mit Uhrzeit"][0]
check("due timed local", t2["due"]["time"] == "09:30" and not t2["due"]["allDay"], t2["due"])
check("description", t2["description"] == "Zeile 1\nZeile 2", repr(t2["description"]))
check("counts", r["counts"]["open"] == 4 and r["counts"]["overdue"] == 1, r["counts"])
check("first is overdue", r["tasks"][0]["section"] == "overdue", [t["section"] for t in r["tasks"]])
check("group counts", r["counts"]["groups"].get("overdue") == 1 and sum(r["counts"]["groups"].values()) == len(r["tasks"]), r["counts"])
check("undated last", r["tasks"][-1]["section"] == "nodate", [t["section"] for t in r["tasks"]])
# subtask
r = call("add", list=auf["href"], summary="Unteraufgabe", parent=t1["uid"])
check("add subtask", r["ok"], r)
r = call("tasks", sort="due", group="due")
idx = [t["summary"][:9] for t in r["tasks"]]
sub = [t for t in r["tasks"] if t["summary"] == "Unteraufgabe"][0]
pos = [i for i, t in enumerate(r["tasks"]) if t["uid"] == t1["uid"]][0]
check("subtask after parent, depth 1", r["tasks"][pos+1]["summary"] == "Unteraufgabe" and sub["depth"] == 1, idx)
# lists filter
r = call("tasks", lists=[priv["href"]])
check("list filter", [t["summary"] for t in r["tasks"]] == ["Ohne Datum"], [t["summary"] for t in r["tasks"]])
# complete / reopen
r = call("complete", href=h1, done=True); check("complete", r["ok"] and not r.get("advanced"), r)
r = call("tasks"); check("completed hidden", all(t["href"] != h1 for t in r["tasks"]), "")
r = call("tasks", showCompleted="today"); d = [t for t in r["tasks"] if t["href"] == h1]
check("completed shown today", d and d[0]["done"] and d[0]["section"] == "done" and d[0]["group"] == "done", d)
r = call("complete", href=h1, done=False); check("reopen", r["ok"], r)
r = call("tasks"); d = [t for t in r["tasks"] if t["href"] == h1]
check("reopened visible", d and not d[0]["done"], d)
# update
r = call("update", href=h2, set={"summary": "Neuer Titel", "due": None, "priority": 5}); check("update", r["ok"], r)
r = call("tasks"); d = [t for t in r["tasks"] if t["href"] == h2][0]
check("update applied", d["summary"] == "Neuer Titel" and d["due"] is None and d["priority"] == 5, d)
r = call("update", href=h2, set={"due": {"date": "2026-12-24", "time": "18:00"}}); check("update due", r["ok"], r)
r = call("tasks"); d = [t for t in r["tasks"] if t["href"] == h2][0]
check("update due applied", d["due"]["date"] == "2026-12-24" and d["due"]["time"] == "18:00", d["due"])
# status
r = call("update", href=h2, set={"status": "IN-PROCESS", "percent": 40}); check("status in-process", r["ok"], r)
r = call("tasks"); d = [t for t in r["tasks"] if t["href"] == h2][0]
check("status in-process applied", d["status"] == "IN-PROCESS" and d["percent"] == 40 and not d["done"], d)
r = call("update", href=h2, set={"status": "CANCELLED"}); check("status cancelled", r["ok"], r)
r = call("tasks", showCompleted="always"); d = [t for t in r["tasks"] if t["href"] == h2][0]
check("cancelled is done", d["done"] and d["cancelled"] and d["status"] == "CANCELLED", d)
r = call("update", href=h2, set={"status": "NEEDS-ACTION"}); check("status reset", r["ok"], r)
r = call("tasks"); d = [t for t in r["tasks"] if t["href"] == h2][0]
check("needs-action applied", d["status"] == "NEEDS-ACTION" and d["percent"] == 0 and not d["done"], d)
r = call("update", href=h2, set={"status": ""}); check("status none", r["ok"], r)
r = call("tasks"); d = [t for t in r["tasks"] if t["href"] == h2][0]
check("no status applied", d["status"] == "" and not d["done"], d)
r = call("add", list=auf["href"], summary="Ohne Status", status=""); hn = r.get("href")
r = call("tasks"); d = [t for t in r["tasks"] if t["href"] == hn][0]
check("add without status", d["status"] == "" and not d["done"], d)
r = call("complete", href=hn, done=True); r = call("complete", href=hn, done=False, openStatus="")
r = call("tasks"); d = [t for t in r["tasks"] if t["href"] == hn][0]
check("reopen without status", d["status"] == "" and not d["done"], d)
call("delete", href=hn)
r = call("update", href=h2, set={"status": "BOGUS"}); check("bad status refused", not r["ok"] and r["error"] == "bad_request", r)
# recurring: insert raw object
import urllib.request
ics = ("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:test\r\nBEGIN:VTODO\r\nUID:rec-1\r\nDTSTAMP:20261201T000000Z\r\n"
       "SUMMARY:Müll rausbringen\r\nDUE;VALUE=DATE:20261208\r\nDTSTART;VALUE=DATE:20261207\r\nRRULE:FREQ=WEEKLY;INTERVAL=2\r\n"
       "BEGIN:VALARM\r\nACTION:DISPLAY\r\nDESCRIPTION:x\r\nTRIGGER:-PT15M\r\nEND:VALARM\r\nX-CUSTOM;X-P=\"a:b\":keep me\r\nEND:VTODO\r\nEND:VCALENDAR\r\n")
pw = urllib.request.HTTPPasswordMgrWithDefaultRealm(); pw.add_password(None, URL.split("/dav.php")[0].rstrip("/") + "/", "tester", "geheim")
op = urllib.request.build_opener(urllib.request.HTTPDigestAuthHandler(pw), urllib.request.HTTPBasicAuthHandler(pw))
rec = auf["href"] + "rec-1.ics"
op.open(urllib.request.Request(rec, data=ics.encode(), method="PUT", headers={"Content-Type": "text/calendar"}))
r = call("complete", href=rec, done=True)
check("recurring advanced", r["ok"] and r.get("advanced") and r.get("nextDue") == "2026-12-22", r)
body = op.open(urllib.request.Request(rec)).read().decode()
check("recurring keeps alarm + x-prop", "BEGIN:VALARM" in body and "X-CUSTOM;X-P=\"a:b\":keep me" in body and "DTSTART;VALUE=DATE:20261221" in body, body)
check("recurring props before alarm", body.index("DUE;") < body.index("BEGIN:VALARM"), body)
# delete
r = call("delete", href=h3); check("delete", r["ok"], r)
r = call("delete", href=h3); check("delete twice", r["ok"] and r.get("alreadyGone"), r)
# wrong password
ENV["CALDAV_TASKS_PASSWORD"] = "falsch"
r = call("lists"); check("auth_failed code", not r["ok"] and r["error"] == "auth_failed", r)
r = call("tasks"); check("stale cache on error", r["ok"] and r["stale"] and r["staleError"] == "auth_failed", {k: r.get(k) for k in ("ok","stale","staleError","error")})
ENV["CALDAV_TASKS_PASSWORD"] = "geheim"
r = call("lists", url="http://127.0.0.1:1/"); check("network error code", not r["ok"] and r["error"] in ("network",), r)
r = call("lists", url=""); check("no_url", r["error"] == "no_url", r)
r = call("lists", user=""); check("no_user", r["error"] == "no_user", r)
# static: every config page declares every key Plasma passes to it
gen = subprocess.run([sys.executable, str(Path(__file__).resolve().parent.parent / "tools/gen_cfg_props.py"), "--check"],
                     capture_output=True, text=True)
check("config pages declare all keys", gen.returncode == 0, gen.stdout + gen.stderr)
print("\nFAILURES:", fails)
sys.exit(1 if fails else 0)
