#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Gerald Drißner
# SPDX-License-Identifier: GPL-3.0-or-later
"""
Backend of the "Hakerl" Plasma widget (CalDAV tasks).

Speaks CalDAV (RFC 4791) to any standards compliant server (Baïkal, Radicale,
Nextcloud, mailbox.org, ...) and reads or changes VTODO entries. Uses only the
Python standard library. The password never appears on the command line: it is
read from KWallet (or the Secret Service, or an environment variable for tests).

Call:   caldav_tasks.py <command> <base64 encoded JSON with the arguments>
Output: exactly one JSON object on stdout, {"ok": true, ...} or
        {"ok": false, "error": "<code>", "message": "<details>"}.
"""

from __future__ import annotations

import base64
import calendar as _cal
import hashlib
import json
import os
import re
import shutil
import socket
import ssl
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
import xml.etree.ElementTree as ET
from datetime import date, datetime, timedelta, timezone

try:
    from zoneinfo import ZoneInfo
except ImportError:  # pragma: no cover
    ZoneInfo = None  # type: ignore

VERSION = "1.3.0"
APP_ID = "CalDAV Tasks"  # KWallet application name; kept stable so stored passwords stay valid
WALLET_FOLDER = "CalDAV Tasks"
PRODID = f"-//drissner.media//Hakerl {VERSION}//EN"
USER_AGENT = f"Hakerl/{VERSION} (Plasma CalDAV tasks)"
TIMEOUT = 25

DAV = "DAV:"
CALDAV = "urn:ietf:params:xml:ns:caldav"
APPLE = "http://apple.com/ns/ical/"
CS = "http://calendarserver.org/ns/"


class Fail(Exception):
    """Error with a stable code that the widget translates."""

    def __init__(self, code: str, message: str = "", **extra):
        super().__init__(message or code)
        self.code = code
        self.message = message
        self.extra = extra


# --------------------------------------------------------------------------
# Small helpers
# --------------------------------------------------------------------------

def local_tz():
    return datetime.now().astimezone().tzinfo


def now_utc() -> datetime:
    return datetime.now(timezone.utc).replace(microsecond=0)


def ical_utc(dt: datetime) -> str:
    return dt.astimezone(timezone.utc).strftime("%Y%m%dT%H%M%SZ")


def esc_text(value: str) -> str:
    return (value.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,")
            .replace("\r\n", "\\n").replace("\n", "\\n").replace("\r", "\\n"))


def unesc_text(value: str) -> str:
    out, i = [], 0
    while i < len(value):
        ch = value[i]
        if ch == "\\" and i + 1 < len(value):
            nxt = value[i + 1]
            out.append("\n" if nxt in "nN" else nxt)
            i += 2
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def normalize_url(url: str) -> str:
    url = (url or "").strip()
    if not url:
        raise Fail("no_url")
    if "://" not in url:
        url = "https://" + url
    parts = urllib.parse.urlsplit(url)
    if parts.scheme not in ("http", "https") or not parts.hostname:
        raise Fail("bad_url", url)
    path = parts.path or "/"
    return urllib.parse.urlunsplit((parts.scheme, parts.netloc, path, "", ""))


def same_host(a: str, b: str) -> bool:
    pa, pb = urllib.parse.urlsplit(a), urllib.parse.urlsplit(b)
    if (pa.hostname or "").lower() != (pb.hostname or "").lower():
        return False

    def port(p):
        return p.port or (443 if p.scheme == "https" else 80)
    # Allow http -> https on the same host, nothing else.
    if pa.scheme == pb.scheme:
        return port(pa) == port(pb)
    return pa.scheme == "http" and pb.scheme == "https"


# --------------------------------------------------------------------------
# Password storage
# --------------------------------------------------------------------------

def wallet_key(url: str, user: str) -> str:
    host = urllib.parse.urlsplit(normalize_url(url)).netloc.lower()
    return f"{user}@{host}"


class Wallet:
    """KWallet over D-Bus: python-dbus if present, otherwise busctl."""

    SERVICES = (("org.kde.kwalletd6", "/modules/kwalletd6"),
                ("org.kde.kwalletd5", "/modules/kwalletd5"))

    def __init__(self):
        self.service = None
        self.path = None
        self.handle = None
        self.iface = None
        self.mode = None
        try:
            import dbus  # type: ignore
            bus = dbus.SessionBus()
            for svc, path in self.SERVICES:
                try:
                    obj = bus.get_object(svc, path)
                    iface = dbus.Interface(obj, "org.kde.KWallet")
                    iface.isEnabled()
                    self.iface, self.service, self.path, self.mode = iface, svc, path, "dbus"
                    break
                except Exception:
                    continue
        except Exception:
            pass
        if self.mode is None and shutil.which("busctl"):
            for svc, path in self.SERVICES:
                try:
                    self._busctl_raw(svc, path, "isEnabled", "")
                    self.service, self.path, self.mode = svc, path, "busctl"
                    break
                except Fail:
                    continue
        if self.mode is None:
            raise Fail("wallet_unavailable")

    def _busctl_raw(self, svc, path, method, sig, *args):
        cmd = ["busctl", "--user", "--json=short", "--timeout=180", "call",
               svc, path, "org.kde.KWallet", method]
        if sig:
            cmd.append(sig)
            cmd.extend(args)
        try:
            proc = subprocess.run(cmd, capture_output=True, text=True, timeout=200)
        except (OSError, subprocess.TimeoutExpired) as exc:
            raise Fail("wallet_unavailable", str(exc))
        if proc.returncode != 0:
            raise Fail("wallet_unavailable", proc.stderr.strip()[:300])
        try:
            data = json.loads(proc.stdout or "{}").get("data", [])
        except ValueError:
            raise Fail("wallet_unavailable", "busctl output")
        return data[0] if data else None

    def _call(self, method, sig="", *args):
        if self.mode == "dbus":
            import dbus  # type: ignore
            typed = []
            for kind, value in zip(sig, args):
                typed.append({"i": dbus.Int32, "x": dbus.Int64, "b": dbus.Boolean}.get(kind, dbus.String)(value))
            return getattr(self.iface, method)(*typed, signature=sig or None, timeout=180)
        conv = []
        for kind, value in zip(sig, args):
            conv.append(("true" if value else "false") if kind == "b" else str(value))
        return self._busctl_raw(self.service, self.path, method, sig, *conv)

    def open(self):
        if self.handle is not None:
            return
        name = str(self._call("networkWallet"))
        handle = int(self._call("open", "sxs", name, 0, APP_ID))
        if handle < 0:
            raise Fail("wallet_denied")
        self.handle = handle

    def close(self):
        if self.handle is not None:
            try:
                self._call("close", "ibs", self.handle, False, APP_ID)
            except Exception:
                pass
            self.handle = None

    def read(self, key: str) -> str | None:
        self.open()
        if not bool(self._call("hasEntry", "isss", self.handle, WALLET_FOLDER, key, APP_ID)):
            return None
        value = str(self._call("readPassword", "isss", self.handle, WALLET_FOLDER, key, APP_ID))
        return value or None

    def write(self, key: str, secret: str):
        self.open()
        if not bool(self._call("hasFolder", "iss", self.handle, WALLET_FOLDER, APP_ID)):
            self._call("createFolder", "iss", self.handle, WALLET_FOLDER, APP_ID)
        if self.mode == "busctl" and shutil.which("kwallet-query"):
            # kwallet-query reads the secret from stdin: it never shows up in /proc.
            name = str(self._call("networkWallet"))
            proc = subprocess.run(["kwallet-query", "-f", WALLET_FOLDER, "-w", key, name],
                                  input=secret, capture_output=True, text=True, timeout=200)
            if proc.returncode == 0:
                return
        rc = int(self._call("writePassword", "issss", self.handle, WALLET_FOLDER, key, secret, APP_ID))
        if rc != 0:
            raise Fail("wallet_write_failed", str(rc))


def secret_tool_read(key: str) -> str | None:
    if not shutil.which("secret-tool"):
        return None
    try:
        proc = subprocess.run(["secret-tool", "lookup", "application", "caldav-tasks", "account", key],
                              capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired):
        return None
    if proc.returncode != 0:
        return None
    return proc.stdout.rstrip("\n") or None


def secret_tool_store(key: str, secret: str) -> bool:
    """Secret Service fallback (GNOME keyring, KeePassXC, ...). Reads the secret from stdin."""
    if not shutil.which("secret-tool"):
        return False
    try:
        proc = subprocess.run(["secret-tool", "store", "--label", f"Hakerl: {key}",
                               "application", "caldav-tasks", "account", key],
                              input=secret, capture_output=True, text=True, timeout=120)
    except (OSError, subprocess.TimeoutExpired):
        return False
    return proc.returncode == 0


def get_password(url: str, user: str) -> str:
    env = os.environ.get("CALDAV_TASKS_PASSWORD")
    if env:
        return env
    key = wallet_key(url, user)
    wallet_error = None
    try:
        wallet = Wallet()
        try:
            value = wallet.read(key)
        finally:
            wallet.close()
        if value:
            return value
    except Fail as exc:
        wallet_error = exc
    value = secret_tool_read(key)
    if value:
        return value
    if wallet_error and wallet_error.code == "wallet_denied":
        raise wallet_error
    raise Fail("no_password", key)


def store_password(url: str, user: str, prompt: str = "") -> str:
    key = wallet_key(url, user)
    text = (prompt or "Password for %1").replace("%1", key)
    if not shutil.which("kdialog"):
        raise Fail("kdialog_missing")
    try:
        proc = subprocess.run(["kdialog", "--title", "Hakerl", "--password", text],
                              capture_output=True, text=True, timeout=600)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise Fail("cancelled", str(exc))
    if proc.returncode != 0:
        raise Fail("cancelled")
    secret = proc.stdout.rstrip("\n")
    if not secret:
        raise Fail("cancelled")
    try:
        wallet = Wallet()
    except Fail as exc:
        if exc.code == "wallet_unavailable" and secret_tool_store(key, secret):
            return key
        raise
    try:
        wallet.write(key, secret)
    finally:
        wallet.close()
    return key


# --------------------------------------------------------------------------
# HTTP / WebDAV
# --------------------------------------------------------------------------

class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class Dav:
    def __init__(self, url: str, user: str, password: str, auth: str = "auto",
                 verify_tls: bool = True):
        if not user:
            raise Fail("no_user")
        self.base = normalize_url(url)
        parts = urllib.parse.urlsplit(self.base)
        self.origin = f"{parts.scheme}://{parts.netloc}"
        self.user = user
        self.auth = (auth or "auto").lower()
        ctx = ssl.create_default_context()
        if not verify_tls:
            ctx.check_hostname = False
            ctx.verify_mode = ssl.CERT_NONE
        handlers = [urllib.request.HTTPSHandler(context=ctx), _NoRedirect()]
        self.basic_header = None
        if self.auth == "basic":
            token = base64.b64encode(f"{user}:{password}".encode("utf-8")).decode("ascii")
            self.basic_header = "Basic " + token
        else:
            mgr = urllib.request.HTTPPasswordMgrWithDefaultRealm()
            mgr.add_password(None, self.origin + "/", user, password)
            handlers.append(urllib.request.HTTPDigestAuthHandler(mgr))
            if self.auth != "digest":
                handlers.append(urllib.request.HTTPBasicAuthHandler(mgr))
        self.opener = urllib.request.build_opener(*handlers)

    def abs(self, href: str) -> str:
        return urllib.parse.urljoin(self.base, href)

    def request(self, method: str, url: str, body: bytes | None = None,
                headers: dict | None = None, depth: str | None = None):
        url = self.abs(url)
        hdrs = {"User-Agent": USER_AGENT}
        if body is not None and "Content-Type" not in (headers or {}):
            hdrs["Content-Type"] = "application/xml; charset=utf-8"
        if depth is not None:
            hdrs["Depth"] = depth
        hdrs.update(headers or {})
        for _hop in range(6):
            if not same_host(self.origin, url):
                raise Fail("redirect_other_host", url)
            req_headers = dict(hdrs)
            if self.basic_header:
                req_headers["Authorization"] = self.basic_header
            req = urllib.request.Request(url, data=body, method=method, headers=req_headers)
            try:
                with self.opener.open(req, timeout=TIMEOUT) as resp:
                    return resp.status, resp.headers, resp.read(), url
            except urllib.error.HTTPError as exc:
                if exc.code in (301, 302, 303, 307, 308) and exc.headers.get("Location"):
                    url = urllib.parse.urljoin(url, exc.headers["Location"])
                    continue
                try:
                    data = exc.read()
                except Exception:
                    data = b""
                return exc.code, exc.headers, data, url
            except urllib.error.URLError as exc:
                reason = exc.reason
                if isinstance(reason, ssl.SSLError):
                    raise Fail("tls", str(reason))
                if isinstance(reason, (socket.timeout, TimeoutError)):
                    raise Fail("timeout", str(reason))
                if isinstance(reason, socket.gaierror):
                    raise Fail("dns", str(reason))
                raise Fail("network", str(reason))
            except ValueError as exc:
                # urllib: unsupported auth scheme or digest retry limit
                raise Fail("auth_failed", str(exc))
            except (socket.timeout, TimeoutError) as exc:
                raise Fail("timeout", str(exc))
            except (ConnectionError, OSError) as exc:
                raise Fail("network", str(exc))
        raise Fail("too_many_redirects", url)

    @staticmethod
    def check(status: int, data: bytes, allowed=(200, 207)):
        if status in allowed:
            return
        if status == 401:
            raise Fail("auth_failed")
        if status == 403:
            raise Fail("forbidden")
        if status == 404:
            raise Fail("not_found")
        if status == 412:
            raise Fail("conflict")
        if status >= 500:
            raise Fail("server", str(status))
        raise Fail("http", str(status))

    def propfind(self, url: str, props: str, depth: str = "0"):
        body = (f'<?xml version="1.0" encoding="utf-8"?>'
                f'<d:propfind xmlns:d="DAV:" xmlns:c="{CALDAV}" xmlns:a="{APPLE}" xmlns:cs="{CS}">'
                f'<d:prop>{props}</d:prop></d:propfind>').encode("utf-8")
        status, _h, data, final = self.request("PROPFIND", url, body, depth=depth)
        self.check(status, data)
        return parse_multistatus(data), final


def parse_multistatus(data: bytes) -> list[tuple[str, dict]]:
    try:
        root = ET.fromstring(data)
    except ET.ParseError as exc:
        raise Fail("bad_response", str(exc))
    out = []
    for resp in root.findall(f"{{{DAV}}}response"):
        href_el = resp.find(f"{{{DAV}}}href")
        if href_el is None or not href_el.text:
            continue
        props = {}
        for propstat in resp.findall(f"{{{DAV}}}propstat"):
            status_el = propstat.find(f"{{{DAV}}}status")
            if status_el is not None and status_el.text and " 200" not in status_el.text:
                continue
            prop = propstat.find(f"{{{DAV}}}prop")
            if prop is None:
                continue
            for child in prop:
                props[child.tag] = child
        out.append((urllib.parse.unquote(href_el.text.strip()), props))
    return out


def first_href(element) -> str | None:
    if element is None:
        return None
    href = element.find(f"{{{DAV}}}href")
    if href is not None and href.text:
        return urllib.parse.unquote(href.text.strip())
    return None


def quote_href(href: str) -> str:
    return urllib.parse.quote(href, safe="/:@!$&'()*+,;=-._~%")


# --------------------------------------------------------------------------
# Discovery
# --------------------------------------------------------------------------

def find_principal(dav: Dav) -> str:
    candidates = [dav.base]
    well_known = dav.origin + "/.well-known/caldav"
    if dav.base.rstrip("/") != well_known:
        candidates.append(well_known)
    last_error = None
    for start in candidates:
        try:
            res, final = dav.propfind(start, "<d:current-user-principal/>")
        except Fail as exc:
            if exc.code in ("auth_failed", "tls", "dns", "network", "timeout", "forbidden"):
                raise
            last_error = exc
            continue
        for _href, props in res:
            principal = first_href(props.get(f"{{{DAV}}}current-user-principal"))
            if principal:
                return urllib.parse.urljoin(final, quote_href(principal))
    raise last_error or Fail("no_principal")


def find_home(dav: Dav, principal: str) -> str:
    res, final = dav.propfind(principal, "<c:calendar-home-set/>")
    for _href, props in res:
        home = first_href(props.get(f"{{{CALDAV}}}calendar-home-set"))
        if home:
            return urllib.parse.urljoin(final, quote_href(home))
    raise Fail("no_calendar_home")


def normalize_color(value: str | None) -> str:
    if not value:
        return ""
    value = value.strip()
    if re.fullmatch(r"#[0-9a-fA-F]{8}", value):
        return value[:7].upper()
    if re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        return value.upper()
    return ""


def discover_lists(dav: Dav) -> list[dict]:
    principal = find_principal(dav)
    home = find_home(dav, principal)
    res, final = dav.propfind(
        home,
        "<d:resourcetype/><d:displayname/><c:supported-calendar-component-set/>"
        "<a:calendar-color/><d:current-user-privilege-set/><cs:getctag/>",
        depth="1")
    lists = []
    for href, props in res:
        rtype = props.get(f"{{{DAV}}}resourcetype")
        if rtype is None or rtype.find(f"{{{CALDAV}}}calendar") is None:
            continue
        comps = props.get(f"{{{CALDAV}}}supported-calendar-component-set")
        names = []
        if comps is not None:
            names = [c.get("name", "").upper() for c in comps.findall(f"{{{CALDAV}}}comp")]
        has_tasks = not names or "VTODO" in names
        has_journal = not names or "VJOURNAL" in names
        if not has_tasks and not has_journal:
            continue
        name_el = props.get(f"{{{DAV}}}displayname")
        color_el = props.get(f"{{{APPLE}}}calendar-color")
        writable = True
        privs = props.get(f"{{{DAV}}}current-user-privilege-set")
        if privs is not None:
            tags = {p.tag for priv in privs.findall(f"{{{DAV}}}privilege") for p in priv}
            writable = bool(tags & {f"{{{DAV}}}write", f"{{{DAV}}}write-content", f"{{{DAV}}}all",
                                    f"{{{DAV}}}bind"})
        abs_href = urllib.parse.urljoin(final, quote_href(href))
        if not abs_href.endswith("/"):
            abs_href += "/"
        display = (name_el.text or "").strip() if name_el is not None else ""
        lists.append({
            "href": abs_href,
            "name": display or href.rstrip("/").rsplit("/", 1)[-1],
            "color": normalize_color(color_el.text if color_el is not None else None),
            "writable": writable,
            "onlyTasks": names == ["VTODO"],
            "tasks": has_tasks,
            "journal": has_journal,
        })
    lists.sort(key=lambda l: l["name"].lower())
    return lists


# --------------------------------------------------------------------------
# iCalendar
# --------------------------------------------------------------------------

def unfold(text: str) -> list[str]:
    lines: list[str] = []
    for raw in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        if raw[:1] in (" ", "\t") and lines:
            lines[-1] += raw[1:]
        elif raw:
            lines.append(raw)
    return lines


def fold(line: str) -> str:
    data = line.encode("utf-8")
    if len(data) <= 75:
        return line
    parts, current, size, limit = [], [], 0, 75
    for ch in line:
        width = len(ch.encode("utf-8"))
        if size + width > limit:
            parts.append("".join(current))
            current, size, limit = [], 0, 74
        current.append(ch)
        size += width
    parts.append("".join(current))
    return "\r\n ".join(parts)


def split_line(line: str) -> tuple[str, dict, str]:
    in_quotes, colon = False, -1
    for i, ch in enumerate(line):
        if ch == '"':
            in_quotes = not in_quotes
        elif ch == ":" and not in_quotes:
            colon = i
            break
    if colon < 0:
        return line.upper(), {}, ""
    head, value = line[:colon], line[colon + 1:]
    parts, buf, in_quotes = [], [], False
    for ch in head:
        if ch == '"':
            in_quotes = not in_quotes
            buf.append(ch)
        elif ch == ";" and not in_quotes:
            parts.append("".join(buf))
            buf = []
        else:
            buf.append(ch)
    parts.append("".join(buf))
    name = parts[0].upper()
    params = {}
    for p in parts[1:]:
        if "=" in p:
            k, v = p.split("=", 1)
            params[k.upper()] = v.strip('"')
    return name, params, value


class Todo:
    """Line based view on one calendar object; changes only what it must.
    kind is the component it works on: VTODO for tasks, VJOURNAL for notes
    and journal entries."""

    def __init__(self, text: str, kind: str = "VTODO"):
        self.kind = kind
        self.lines = unfold(text)
        self.start, self.end = self._find()

    def _find(self):
        start = None
        depth = 0
        for i, line in enumerate(self.lines):
            upper = line.upper()
            if upper == "BEGIN:" + self.kind and start is None:
                start = i
                depth = 0
                continue
            if start is not None:
                if upper.startswith("BEGIN:"):
                    depth += 1
                elif upper.startswith("END:"):
                    if depth == 0 and upper == "END:" + self.kind:
                        return start, i
                    depth -= 1
        raise Fail("no_" + self.kind.lower())

    def _top_level(self):
        depth = 0
        for i in range(self.start + 1, self.end):
            upper = self.lines[i].upper()
            if upper.startswith("BEGIN:"):
                depth += 1
                continue
            if upper.startswith("END:"):
                depth -= 1
                continue
            if depth == 0:
                yield i

    def get(self, name: str):
        name = name.upper()
        for i in self._top_level():
            n, params, value = split_line(self.lines[i])
            if n == name:
                return params, value
        return None

    def get_all(self, name: str):
        name = name.upper()
        out = []
        for i in self._top_level():
            n, params, value = split_line(self.lines[i])
            if n == name:
                out.append((params, value))
        return out

    def remove(self, name: str):
        name = name.upper()
        keep = [i for i in self._top_level() if split_line(self.lines[i])[0] == name]
        for i in reversed(keep):
            del self.lines[i]
            self.end -= 1

    def set(self, name: str, value: str, params: dict | None = None):
        self.remove(name)
        head = name.upper()
        for k, v in (params or {}).items():
            if re.search(r'[;:,]', v):
                v = f'"{v}"'
            head += f";{k}={v}"
        self.lines.insert(self.start + 1, f"{head}:{value}")
        self.end += 1

    def serialize(self) -> bytes:
        return ("\r\n".join(fold(l) for l in self.lines) + "\r\n").encode("utf-8")

    def touch(self):
        stamp = ical_utc(now_utc())
        self.set("DTSTAMP", stamp)
        self.set("LAST-MODIFIED", stamp)
        seq = self.get("SEQUENCE")
        if seq is not None:
            try:
                self.set("SEQUENCE", str(int(seq[1].strip()) + 1))
            except ValueError:
                pass


def parse_when(value: str, params: dict):
    """Returns (kind, local datetime or date) or None. kind is 'date' or 'datetime'."""
    value = value.strip()
    if params.get("VALUE", "").upper() == "DATE" or re.fullmatch(r"\d{8}", value):
        m = re.fullmatch(r"(\d{4})(\d{2})(\d{2})", value[:8])
        if not m:
            return None
        try:
            return "date", date(int(m[1]), int(m[2]), int(m[3]))
        except ValueError:
            return None
    m = re.fullmatch(r"(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})(Z?)", value)
    if not m:
        return None
    try:
        naive = datetime(int(m[1]), int(m[2]), int(m[3]), int(m[4]), int(m[5]), int(m[6]))
    except ValueError:
        return None
    if m[7]:
        return "datetime", naive.replace(tzinfo=timezone.utc).astimezone(local_tz())
    tzid = params.get("TZID", "").strip().lstrip("/")
    if tzid and ZoneInfo is not None:
        for candidate in (tzid, tzid.split("/", 2)[-1] if tzid.count("/") >= 2 else tzid):
            try:
                return "datetime", naive.replace(tzinfo=ZoneInfo(candidate)).astimezone(local_tz())
            except Exception:
                continue
    return "datetime", naive.replace(tzinfo=local_tz())


def when_info(parsed):
    if not parsed:
        return None
    kind, val = parsed
    if kind == "date":
        end = datetime(val.year, val.month, val.day, 23, 59, 59, tzinfo=local_tz())
        return {"date": val.isoformat(), "time": "", "allDay": True, "ts": int(end.timestamp())}
    return {"date": val.date().isoformat(), "time": val.strftime("%H:%M"), "allDay": False,
            "ts": int(val.timestamp())}


def todo_to_dict(todo: Todo, href: str, etag: str, list_href: str) -> dict:
    def text(name):
        got = todo.get(name)
        return unesc_text(got[1]) if got else ""

    status = text("STATUS").upper()
    completed_prop = todo.get("COMPLETED")
    percent = 0
    if todo.get("PERCENT-COMPLETE"):
        try:
            percent = int(todo.get("PERCENT-COMPLETE")[1].strip())
        except ValueError:
            percent = 0
    if status:
        done = status in ("COMPLETED", "CANCELLED")
    else:
        done = completed_prop is not None or percent >= 100
    due = todo.get("DUE")
    start = todo.get("DTSTART")
    completed = parse_when(completed_prop[1], completed_prop[0]) if completed_prop else None
    created = todo.get("CREATED")
    created_p = parse_when(created[1], created[0]) if created else None
    priority = 0
    if todo.get("PRIORITY"):
        try:
            priority = max(0, min(9, int(todo.get("PRIORITY")[1].strip())))
        except ValueError:
            priority = 0
    parent = ""
    for params, value in todo.get_all("RELATED-TO"):
        if params.get("RELTYPE", "PARENT").upper() == "PARENT":
            parent = value.strip()
            break
    categories = categories_of(todo)
    rrule = todo.get("RRULE")
    return {
        "href": href,
        "etag": etag,
        "list": list_href,
        "uid": text("UID"),
        "summary": text("SUMMARY"),
        "description": text("DESCRIPTION"),
        "status": status,
        "done": done,
        "cancelled": status == "CANCELLED",
        "percent": percent,
        "priority": priority,
        "due": when_info(parse_when(due[1], due[0])) if due else None,
        "start": when_info(parse_when(start[1], start[0])) if start else None,
        "completedTs": int(completed[1].timestamp()) if completed and completed[0] == "datetime" else
                       (int(datetime(completed[1].year, completed[1].month, completed[1].day,
                                     tzinfo=local_tz()).timestamp()) if completed else 0),
        "createdTs": int(created_p[1].timestamp()) if created_p and created_p[0] == "datetime" else 0,
        "parent": parent,
        "categories": categories,
        "recurring": rrule is not None,
    }


def categories_of(obj: Todo) -> list[str]:
    out = []
    for _params, value in obj.get_all("CATEGORIES"):
        out += [unesc_text(c).strip() for c in re.split(r"(?<!\\),", value) if c.strip()]
    return out


def clean_categories(value) -> list[str]:
    """List or comma separated text -> unique, non-empty names in their order."""
    if isinstance(value, str):
        value = value.split(",")
    out = []
    for item in value or []:
        name = str(item).strip()
        if name and name.casefold() not in {o.casefold() for o in out}:
            out.append(name)
    return out


def journal_to_dict(obj: Todo, href: str, etag: str, list_href: str) -> dict:
    """VJOURNAL as jtx Board uses it: without DTSTART a note, with DTSTART a journal entry."""
    def text(name):
        got = obj.get(name)
        return unesc_text(got[1]) if got else ""

    def stamp(name):
        got = obj.get(name)
        parsed = parse_when(got[1], got[0]) if got else None
        if not parsed:
            return 0
        kind, val = parsed
        return int(val.timestamp()) if kind == "datetime" else day_start(val)

    start = obj.get("DTSTART")
    parsed = parse_when(start[1], start[0]) if start else None
    sort_ts = 0
    if parsed:
        sort_ts = int(parsed[1].timestamp()) if parsed[0] == "datetime" else day_start(parsed[1])
    return {
        "href": href,
        "etag": etag,
        "list": list_href,
        "uid": text("UID"),
        "kind": "journal" if start is not None else "note",
        "summary": text("SUMMARY"),
        "description": text("DESCRIPTION"),
        "status": text("STATUS").upper(),
        "categories": categories_of(obj),
        "date": when_info(parsed),
        "recurring": obj.get("RRULE") is not None,
        "sortTs": sort_ts,
        "modifiedTs": stamp("LAST-MODIFIED") or stamp("DTSTAMP") or stamp("CREATED"),
        "createdTs": stamp("CREATED"),
    }


# --------------------------------------------------------------------------
# Recurrence (simple rules only; everything else is completed normally)
# --------------------------------------------------------------------------

def add_months(d: date, months: int) -> date:
    month = d.month - 1 + months
    year = d.year + month // 12
    month = month % 12 + 1
    day = min(d.day, _cal.monthrange(year, month)[1])
    return d.replace(year=year, month=month, day=day)


def simple_rrule(value: str):
    parts = {}
    for chunk in value.strip().split(";"):
        if "=" in chunk:
            k, v = chunk.split("=", 1)
            parts[k.upper()] = v.upper()
    freq = parts.pop("FREQ", "")
    if freq not in ("DAILY", "WEEKLY", "MONTHLY", "YEARLY"):
        return None
    try:
        interval = int(parts.pop("INTERVAL", "1"))
    except ValueError:
        return None
    until = parts.pop("UNTIL", None)
    parts.pop("WKST", None)
    if parts or interval < 1:
        return None  # BYDAY, COUNT, ... -> not handled here
    return freq, interval, until


def step(value, freq, interval):
    if freq == "DAILY":
        return value + timedelta(days=interval)
    if freq == "WEEKLY":
        return value + timedelta(weeks=interval)
    months = interval if freq == "MONTHLY" else interval * 12
    if isinstance(value, datetime):
        moved = add_months(value.date(), months)
        return value.replace(year=moved.year, month=moved.month, day=moved.day)
    return add_months(value, months)


def advance_recurring(todo: Todo) -> str | None:
    """Moves DUE/DTSTART of a simple recurring task to the next occurrence.
    Returns the new due date (ISO) or None if the task has to be completed."""
    rule = todo.get("RRULE")
    due = todo.get("DUE")
    if not rule or not due:
        return None
    parsed_rule = simple_rrule(rule[1])
    if not parsed_rule:
        return None
    freq, interval, until = parsed_rule
    params, raw = due
    m = re.fullmatch(r"(\d{8})(T\d{6})?(Z?)", raw.strip())
    if not m:
        return None
    if m[2]:
        naive = datetime.strptime(m[1] + m[2], "%Y%m%dT%H%M%S")
        new = step(naive, freq, interval)
        new_raw = new.strftime("%Y%m%dT%H%M%S") + m[3]
        new_date = new.date()
    else:
        d = datetime.strptime(m[1], "%Y%m%d").date()
        new = step(d, freq, interval)
        new_raw = new.strftime("%Y%m%d")
        new_date = new
    if until:
        um = re.match(r"(\d{8})", until)
        if um and new_date > datetime.strptime(um[1], "%Y%m%d").date():
            return None
    todo.set("DUE", new_raw, params)
    start = todo.get("DTSTART")
    if start:
        sparams, sraw = start
        sm = re.fullmatch(r"(\d{8})(T\d{6})?(Z?)", sraw.strip())
        if sm:
            if sm[2]:
                sn = step(datetime.strptime(sm[1] + sm[2], "%Y%m%dT%H%M%S"), freq, interval)
                todo.set("DTSTART", sn.strftime("%Y%m%dT%H%M%S") + sm[3], sparams)
            else:
                sn = step(datetime.strptime(sm[1], "%Y%m%d").date(), freq, interval)
                todo.set("DTSTART", sn.strftime("%Y%m%d"), sparams)
    if todo.get("STATUS"):
        todo.set("STATUS", "NEEDS-ACTION")
    todo.remove("COMPLETED")
    todo.remove("PERCENT-COMPLETE")
    return new_date.isoformat()


# --------------------------------------------------------------------------
# Task operations
# --------------------------------------------------------------------------

REPORT_TODOS = (
    '<?xml version="1.0" encoding="utf-8"?>'
    f'<c:calendar-query xmlns:d="DAV:" xmlns:c="{CALDAV}">'
    '<d:prop><d:getetag/><c:calendar-data/></d:prop>'
    '<c:filter><c:comp-filter name="VCALENDAR"><c:comp-filter name="VTODO"/>'
    '</c:comp-filter></c:filter></c:calendar-query>').encode("utf-8")


REPORT_JOURNALS = REPORT_TODOS.replace(b'name="VTODO"', b'name="VJOURNAL"')


def fetch_list(dav: Dav, list_href: str, kind: str = "VTODO") -> list[dict]:
    """All tasks (VTODO) or all notes and journal entries (VJOURNAL) of one list."""
    body = REPORT_JOURNALS if kind == "VJOURNAL" else REPORT_TODOS
    to_dict = journal_to_dict if kind == "VJOURNAL" else todo_to_dict
    status, _h, data, final = dav.request("REPORT", list_href, body, depth="1")
    dav.check(status, data)
    items = []
    for href, props in parse_multistatus(data):
        cal = props.get(f"{{{CALDAV}}}calendar-data")
        if cal is None or not cal.text:
            continue
        etag_el = props.get(f"{{{DAV}}}getetag")
        try:
            obj = Todo(cal.text, kind)
        except Fail:
            continue
        abs_href = urllib.parse.urljoin(final, quote_href(href))
        items.append(to_dict(obj, abs_href, (etag_el.text or "") if etag_el is not None else "",
                             list_href))
    return items


def load_object(dav: Dav, href: str, kind: str = "VTODO") -> tuple[Todo, str]:
    status, headers, data, _f = dav.request("GET", href, headers={"Accept": "text/calendar"})
    dav.check(status, data, (200,))
    return Todo(data.decode("utf-8", "replace"), kind), headers.get("ETag", "")


def save_object(dav: Dav, href: str, todo: Todo, etag: str):
    headers = {"Content-Type": "text/calendar; charset=utf-8"}
    if etag:
        headers["If-Match"] = etag
    status, _h, data, _f = dav.request("PUT", href, todo.serialize(), headers=headers)
    dav.check(status, data, (200, 201, 204))


def modify(dav: Dav, href: str, change, kind: str = "VTODO") -> dict:
    """GET -> change -> PUT with If-Match. One retry on a concurrent change."""
    for attempt in range(2):
        todo, etag = load_object(dav, href, kind)
        result = change(todo) or {}
        todo.touch()
        try:
            save_object(dav, href, todo, etag)
            return result
        except Fail as exc:
            if exc.code != "conflict" or attempt:
                raise
    raise Fail("conflict")


def due_params(spec: dict | None):
    """spec: {"date": "YYYY-MM-DD", "time": "HH:MM" or ""} -> (value, params) or None."""
    if not spec or not spec.get("date"):
        return None
    try:
        d = datetime.strptime(spec["date"], "%Y-%m-%d").date()
    except ValueError:
        raise Fail("bad_date", str(spec.get("date")))
    tm = (spec.get("time") or "").strip()
    if not tm:
        return d.strftime("%Y%m%d"), {"VALUE": "DATE"}
    try:
        t = datetime.strptime(tm, "%H:%M").time()
    except ValueError:
        raise Fail("bad_date", tm)
    local = datetime.combine(d, t).replace(tzinfo=local_tz())
    return ical_utc(local), {}


# --------------------------------------------------------------------------
# Filtering, sorting, sections
# --------------------------------------------------------------------------

def day_start(d: date) -> int:
    return int(datetime(d.year, d.month, d.day, tzinfo=local_tz()).timestamp())


def section_for(task: dict, today: date, week_end: date) -> str:
    if task["done"]:
        return "done"
    due = task.get("due")
    if not due:
        return "nodate"
    d = date.fromisoformat(due["date"])
    now = time.time()
    if d < today or (not due["allDay"] and due["ts"] < now):
        return "overdue"
    if d == today:
        return "today"
    if d == today + timedelta(days=1):
        return "tomorrow"
    if d <= week_end:
        return "week"
    return "later"


SECTION_ORDER = {"overdue": 0, "today": 1, "tomorrow": 2, "week": 3, "later": 4, "nodate": 5, "done": 9}


def prepare(tasks: list[dict], lists: list[dict], opts: dict) -> tuple[list[dict], dict]:
    today = date.today()
    week_end = today + timedelta(days=(6 - today.weekday()))
    now = time.time()
    show_completed = str(opts.get("showCompleted", "never"))
    within = int(opts.get("dueWithinDays", 0) or 0)
    show_undated = bool(opts.get("showUndated", True))
    hide_future_start = bool(opts.get("hideFutureStart", False))
    subtasks = str(opts.get("subtasks", "indent"))
    sort = str(opts.get("sort", "due"))
    group = str(opts.get("group", "due"))
    list_names = {l["href"]: l for l in lists}

    counts = {"open": 0, "overdue": 0, "today": 0, "done": 0}
    for t in tasks:
        sec = section_for(t, today, week_end)
        t["section"] = sec
        if t["done"]:
            counts["done"] += 1
            continue
        counts["open"] += 1
        if sec == "overdue":
            counts["overdue"] += 1
        elif sec == "today":
            counts["today"] += 1

    def visible(t):
        if t["done"]:
            if show_completed == "never":
                return False
            if show_completed == "today":
                return t["completedTs"] >= day_start(today)
            if show_completed == "week":
                return t["completedTs"] >= day_start(today - timedelta(days=7))
            return True
        if hide_future_start and t.get("start") and t["start"]["ts"] > now and \
                date.fromisoformat(t["start"]["date"]) > today:
            return False
        if not t.get("due"):
            return show_undated
        if within > 0 and t["section"] != "overdue":
            return date.fromisoformat(t["due"]["date"]) <= today + timedelta(days=within)
        return True

    shown = [t for t in tasks if visible(t)]

    def key(t):
        far = 2 ** 40
        due_ts = t["due"]["ts"] if t.get("due") else far
        prio = t["priority"] if t["priority"] else 10
        title = t["summary"].casefold()
        base = (1 if t["done"] else 0,)
        if sort == "priority":
            return base + (prio, due_ts, title)
        if sort == "title":
            return base + (title, due_ts)
        if sort == "created":
            return base + (-t["createdTs"], title)
        return base + (due_ts, prio, title)

    by_uid = {t["uid"]: t for t in shown if t["uid"]}
    children: dict[str, list] = {}
    roots = []
    for t in shown:
        parent = t.get("parent")
        if subtasks != "flat" and parent and parent in by_uid and parent != t["uid"]:
            children.setdefault(parent, []).append(t)
        else:
            roots.append(t)
    if subtasks == "hide":
        roots = [t for t in roots if not (t.get("parent") and t["parent"] in {x["uid"] for x in tasks})]
        children = {}

    def group_key(t):
        if group == "due":
            return (SECTION_ORDER.get(t["section"], 8),)
        if group == "list":
            l = list_names.get(t["list"], {})
            return (1 if t["done"] else 0, l.get("name", "").casefold())
        return ()

    roots.sort(key=lambda t: group_key(t) + key(t))
    out = []
    seen = set()

    def emit(t, depth, section, list_section):
        if id(t) in seen:
            return
        seen.add(id(t))
        row = dict(t)
        row["depth"] = depth
        l = list_names.get(t["list"], {})
        row["listName"] = l.get("name", "")
        row["listColor"] = l.get("color", "")
        if group == "due":
            row["group"] = section
        elif group == "list":
            row["group"] = "done" if t["done"] and depth == 0 else list_section
        else:
            row["group"] = ""
        out.append(row)
        for child in sorted(children.get(t["uid"], []), key=key):
            emit(child, depth + 1, section, list_section)

    for t in roots:
        l = list_names.get(t["list"], {})
        emit(t, 0, t["section"], "list:" + l.get("name", ""))
    group_counts: dict[str, int] = {}
    for row in out:
        if row["group"]:
            group_counts[row["group"]] = group_counts.get(row["group"], 0) + 1
    counts["groups"] = group_counts
    return out, counts


def prepare_entries(entries: list[dict], lists: list[dict], opts: dict) -> tuple[list[dict], list[dict]]:
    """Notes (newest change first, or by title or creation) and journal entries
    (newest date first, only the last journalDays days; 0 = all). With journalAll
    the older entries come along too, marked recent=False, so the search in the
    widget finds them; they are not counted."""
    info = {l["href"]: l for l in lists}
    try:
        days = max(0, int(opts.get("journalDays", 30) or 0))
    except (TypeError, ValueError):
        days = 30
    since = (date.today() - timedelta(days=days)).isoformat() if days > 0 else ""
    keep_older = bool(opts.get("journalAll"))
    order = str(opts.get("notesSort") or "modified")
    notes, journal = [], []
    for e in entries:
        l = info.get(e["list"], {})
        row = dict(e, listName=l.get("name", ""), listColor=l.get("color", ""),
                   categories=", ".join(e.get("categories") or []), section="")
        if e.get("kind") == "note":
            notes.append(row)
            continue
        day = (e.get("date") or {}).get("date", "")
        row["recent"] = not (since and day and day < since)
        if not row["recent"] and not keep_older:
            continue
        row["section"] = day
        journal.append(row)

    def title(e):
        return (e.get("summary") or e.get("description") or "").strip().casefold()

    if order == "title":
        notes.sort(key=lambda e: (title(e), -e.get("modifiedTs", 0)))
    elif order == "created":
        notes.sort(key=lambda e: -(e.get("createdTs") or e.get("modifiedTs", 0)))
    else:
        notes.sort(key=lambda e: -e.get("modifiedTs", 0))
    journal.sort(key=lambda e: (-e.get("sortTs", 0), title(e)))
    return notes, journal


# --------------------------------------------------------------------------
# Cache
# --------------------------------------------------------------------------

def cache_file(url: str, user: str) -> str:
    base = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
    digest = hashlib.sha256(f"{normalize_url(url)}|{user}".encode("utf-8")).hexdigest()[:16]
    return os.path.join(base, "caldav-tasks", f"{digest}.json")


def cache_write(path: str, payload: dict):
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        tmp = path + ".tmp"
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False)
        os.replace(tmp, path)
    except OSError:
        pass


def cache_read(path: str):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return None


# --------------------------------------------------------------------------
# Commands
# --------------------------------------------------------------------------

def make_dav(args: dict) -> Dav:
    url = args.get("url", "")
    user = (args.get("user") or "").strip()
    if not user:
        raise Fail("no_user")
    normalize_url(url)
    password = get_password(url, user)
    return Dav(url, user, password, args.get("auth", "auto"), not args.get("insecure", False))


def cmd_version(_args):
    return {"version": VERSION, "python": sys.version.split()[0]}


def cmd_check(_args):
    """What the widget needs on this computer. Never touches the network."""
    import importlib.util
    dbus_python = importlib.util.find_spec("dbus") is not None
    wallet = False
    wallet_error = ""
    try:
        Wallet()
        wallet = True
    except Fail as exc:
        wallet_error = exc.code
    found = {
        "python": sys.version.split()[0],
        "pythonOk": sys.version_info >= (3, 8),
        "kdialog": shutil.which("kdialog") is not None,
        "dbusPython": dbus_python,
        "busctl": shutil.which("busctl") is not None,
        "kwalletQuery": shutil.which("kwallet-query") is not None,
        "secretTool": shutil.which("secret-tool") is not None,
        "wallet": wallet,
        "walletError": wallet_error,
    }
    missing = []
    if not found["kdialog"]:
        missing.append("kdialog")
    if not found["wallet"] and not found["secretTool"]:
        missing.append("wallet")
    recommended = []
    if found["wallet"] and not found["dbusPython"] and not found["kwalletQuery"]:
        recommended.append("python3-dbus")
    found["missing"] = missing
    found["recommended"] = recommended
    found["ready"] = not missing and found["pythonOk"]
    return found


def cmd_store_password(args):
    user = (args.get("user") or "").strip()
    if not user:
        raise Fail("no_user")
    key = store_password(args.get("url", ""), user, str(args.get("prompt") or ""))
    return {"key": key}


def cmd_lists(args):
    dav = make_dav(args)
    found = discover_lists(dav)
    return {"lists": [l for l in found if l["tasks"]],
            "journalLists": [l for l in found if l["journal"]]}


def cmd_tasks(args):
    url, user = args.get("url", ""), (args.get("user") or "").strip()
    cache = cache_file(url, user) if user and url else None
    wanted = [h for h in (args.get("lists") or []) if h]
    # Notes and journal entries only when one of the two modules is switched on.
    want_entries = bool(args.get("notes")) or bool(args.get("journal"))
    wanted_j = [h for h in (args.get("journalLists") or []) if h]
    try:
        dav = make_dav(args)
        found = discover_lists(dav)
        lists = [l for l in found if l["tasks"]]
        jlists = [l for l in found if l["journal"]]
        known = {l["href"]: l for l in lists}
        selected = [known[h] for h in wanted if h in known] if wanted else lists
        missing = [h for h in wanted if h not in known]
        if args.get("tasks") is False:  # tasks switched off in the widget
            selected, missing = [], []
        tasks, errors = [], []
        for l in selected:
            try:
                tasks += fetch_list(dav, l["href"])
            except Fail as exc:
                errors.append({"list": l["href"], "error": exc.code, "message": exc.message})
        entries, jselected = [], []
        if want_entries:
            jknown = {l["href"]: l for l in jlists}
            jselected = [jknown[h] for h in wanted_j if h in jknown] if wanted_j else jlists
            for l in jselected:
                try:
                    entries += fetch_list(dav, l["href"], "VJOURNAL")
                except Fail as exc:
                    errors.append({"list": l["href"], "error": exc.code, "message": exc.message})
        if errors and len(errors) == len(selected) + len(jselected):
            raise Fail(errors[0]["error"], errors[0]["message"])
        payload = {"lists": lists, "selected": [l["href"] for l in selected], "tasks": tasks,
                   "journalLists": jlists, "selectedJournal": [l["href"] for l in jselected],
                   "entries": entries, "fetchedAt": int(time.time())}
        if cache:
            cache_write(cache, payload)
        stale = False
        stale_error = None
    except Fail as exc:
        cached = cache_read(cache) if cache and exc.code not in ("no_user", "no_url", "bad_url") else None
        if not cached:
            raise
        payload, stale, stale_error, missing, errors = cached, True, exc, [], []
    selected_set = set(payload.get("selected") or [])
    tasks = [t for t in payload["tasks"] if not selected_set or t["list"] in selected_set]
    if args.get("tasks") is False:
        tasks = []
    rows, counts = prepare(tasks, payload["lists"], args)
    notes, journal = [], []
    if want_entries:
        jset = set(payload.get("selectedJournal") or [])
        entries = [e for e in payload.get("entries") or [] if not jset or e["list"] in jset]
        notes, journal = prepare_entries(entries, payload.get("journalLists") or [], args)
    counts["notes"] = len(notes)
    counts["journal"] = sum(1 for e in journal if e.get("recent", True))
    result = {
        "tasks": rows,
        "notes": notes,
        "journal": journal,
        "journalLists": payload.get("journalLists") or [],
        "counts": counts,
        "lists": payload["lists"],
        "fetchedAt": payload.get("fetchedAt", 0),
        "stale": stale,
        "listErrors": errors,
        "missingLists": missing,
    }
    if stale_error is not None:
        result["staleError"] = stale_error.code
        result["staleMessage"] = stale_error.message
    return result


def cmd_complete(args):
    dav = make_dav(args)
    href = args.get("href") or ""
    done = bool(args.get("done", True))
    if not href:
        raise Fail("bad_request", "href")
    reopen_status = str(args.get("openStatus", "NEEDS-ACTION") or "").upper()
    if reopen_status not in ("", "NEEDS-ACTION", "IN-PROCESS"):
        raise Fail("bad_request", "openStatus")

    def change(todo: Todo):
        if done:
            if args.get("advanceRecurring", True):
                nxt = advance_recurring(todo)
                if nxt:
                    return {"advanced": True, "nextDue": nxt}
            stamp = ical_utc(now_utc())
            todo.set("STATUS", "COMPLETED")
            todo.set("COMPLETED", stamp)
            todo.set("PERCENT-COMPLETE", "100")
        else:
            if reopen_status:
                todo.set("STATUS", reopen_status)
            else:
                todo.remove("STATUS")
            todo.remove("COMPLETED")
            todo.remove("PERCENT-COMPLETE")
        return {"advanced": False}

    return modify(dav, href, change)


def cmd_add(args):
    dav = make_dav(args)
    list_href = args.get("list") or ""
    summary = (args.get("summary") or "").strip()
    if not list_href:
        raise Fail("no_list")
    if not summary:
        raise Fail("no_summary")
    uid = str(uuid.uuid4())
    stamp = ical_utc(now_utc())
    lines = ["BEGIN:VCALENDAR", "VERSION:2.0", f"PRODID:{PRODID}", "BEGIN:VTODO",
             f"UID:{uid}", f"DTSTAMP:{stamp}", f"CREATED:{stamp}", f"LAST-MODIFIED:{stamp}",
             f"SUMMARY:{esc_text(summary)}"]
    status = str(args.get("status", "NEEDS-ACTION") or "").upper()
    if status not in ("", "NEEDS-ACTION", "IN-PROCESS"):
        raise Fail("bad_request", "status")
    if status:
        lines.append(f"STATUS:{status}")
    description = (args.get("description") or "").strip()
    if description:
        lines.append(f"DESCRIPTION:{esc_text(description)}")
    due = due_params(args.get("due"))
    if due:
        value, params = due
        head = "DUE" + "".join(f";{k}={v}" for k, v in params.items())
        lines.append(f"{head}:{value}")
    priority = int(args.get("priority", 0) or 0)
    if 1 <= priority <= 9:
        lines.append(f"PRIORITY:{priority}")
    parent = (args.get("parent") or "").strip()
    if parent:
        lines.append(f"RELATED-TO;RELTYPE=PARENT:{parent}")
    lines += ["END:VTODO", "END:VCALENDAR"]
    body = ("\r\n".join(fold(l) for l in lines) + "\r\n").encode("utf-8")
    base = list_href if list_href.endswith("/") else list_href + "/"
    href = urllib.parse.urljoin(dav.abs(base), uid + ".ics")
    status, _h, data, _f = dav.request(
        "PUT", href, body, headers={"Content-Type": "text/calendar; charset=utf-8", "If-None-Match": "*"})
    dav.check(status, data, (200, 201, 204))
    return {"href": href, "uid": uid}


def cmd_update(args):
    dav = make_dav(args)
    href = args.get("href") or ""
    if not href:
        raise Fail("bad_request", "href")
    fields = args.get("set") or {}

    def change(todo: Todo):
        if "summary" in fields:
            summary = (fields.get("summary") or "").strip()
            if not summary:
                raise Fail("no_summary")
            todo.set("SUMMARY", esc_text(summary))
        if "description" in fields:
            description = (fields.get("description") or "").strip()
            if description:
                todo.set("DESCRIPTION", esc_text(description))
            else:
                todo.remove("DESCRIPTION")
        if "due" in fields:
            due = due_params(fields.get("due"))
            if due:
                todo.set("DUE", due[0], due[1])
            else:
                todo.remove("DUE")
        if "status" in fields:
            status = str(fields.get("status") or "").upper()
            if status not in ("", "NEEDS-ACTION", "IN-PROCESS", "COMPLETED", "CANCELLED"):
                raise Fail("bad_request", "status")
            if status:
                todo.set("STATUS", status)
            else:
                todo.remove("STATUS")
            if status == "COMPLETED":
                todo.set("COMPLETED", ical_utc(now_utc()))
                todo.set("PERCENT-COMPLETE", "100")
            else:
                todo.remove("COMPLETED")
                pc = todo.get("PERCENT-COMPLETE")
                if status in ("", "NEEDS-ACTION") or (pc and pc[1].strip() == "100"):
                    todo.remove("PERCENT-COMPLETE")
        if "percent" in fields:
            percent = max(0, min(100, int(fields.get("percent") or 0)))
            if percent:
                todo.set("PERCENT-COMPLETE", str(percent))
            else:
                todo.remove("PERCENT-COMPLETE")
        if "priority" in fields:
            priority = int(fields.get("priority") or 0)
            if 1 <= priority <= 9:
                todo.set("PRIORITY", str(priority))
            else:
                todo.remove("PRIORITY")
        return {}

    return modify(dav, href, change)


def cmd_entry_add(args):
    """New note (no date) or journal entry (DTSTART, today unless given)."""
    dav = make_dav(args)
    list_href = args.get("list") or ""
    kind = args.get("kind")
    summary = (args.get("summary") or "").strip()
    description = (args.get("description") or "").strip()
    if kind not in ("note", "journal"):
        raise Fail("bad_request", "kind")
    if not list_href:
        raise Fail("no_list")
    if not summary and not description:
        raise Fail("no_summary")
    uid = str(uuid.uuid4())
    stamp = ical_utc(now_utc())
    lines = ["BEGIN:VCALENDAR", "VERSION:2.0", f"PRODID:{PRODID}", "BEGIN:VJOURNAL",
             f"UID:{uid}", f"DTSTAMP:{stamp}", f"CREATED:{stamp}", f"LAST-MODIFIED:{stamp}"]
    if summary:
        lines.append(f"SUMMARY:{esc_text(summary)}")
    if description:
        lines.append(f"DESCRIPTION:{esc_text(description)}")
    if kind == "journal":
        value, params = due_params(args.get("date") or {"date": date.today().isoformat(), "time": ""})
        lines.append("DTSTART" + "".join(f";{k}={v}" for k, v in params.items()) + f":{value}")
    cats = clean_categories(args.get("categories"))
    if cats:
        lines.append("CATEGORIES:" + ",".join(esc_text(c) for c in cats))
    lines += ["END:VJOURNAL", "END:VCALENDAR"]
    body = ("\r\n".join(fold(l) for l in lines) + "\r\n").encode("utf-8")
    base = list_href if list_href.endswith("/") else list_href + "/"
    href = urllib.parse.urljoin(dav.abs(base), uid + ".ics")
    status, _h, data, _f = dav.request(
        "PUT", href, body, headers={"Content-Type": "text/calendar; charset=utf-8", "If-None-Match": "*"})
    dav.check(status, data, (200, 201, 204))
    return {"href": href, "uid": uid}


def cmd_entry_update(args):
    """Changes title, text, date or categories of a note or journal entry;
    everything else in the entry stays as it is."""
    dav = make_dav(args)
    href = args.get("href") or ""
    if not href:
        raise Fail("bad_request", "href")
    fields = args.get("set") or {}

    def change(obj: Todo):
        for key, prop in (("summary", "SUMMARY"), ("description", "DESCRIPTION")):
            if key in fields:
                value = (fields.get(key) or "").strip()
                if value:
                    obj.set(prop, esc_text(value))
                else:
                    obj.remove(prop)
        if obj.get("SUMMARY") is None and obj.get("DESCRIPTION") is None:
            raise Fail("no_summary")
        if "date" in fields:
            when = due_params(fields.get("date"))
            if when:
                obj.set("DTSTART", when[0], when[1])
            elif obj.get("RRULE") is not None:
                raise Fail("bad_request", "date")
            else:
                obj.remove("DTSTART")
        if "categories" in fields:
            obj.remove("CATEGORIES")
            cats = clean_categories(fields.get("categories"))
            if cats:
                obj.set("CATEGORIES", ",".join(esc_text(c) for c in cats))
        return {}

    return modify(dav, href, change, "VJOURNAL")


def cmd_delete(args):
    dav = make_dav(args)
    href = args.get("href") or ""
    if not href:
        raise Fail("bad_request", "href")
    headers = {}
    if args.get("etag"):
        headers["If-Match"] = args["etag"]
    status, _h, data, _f = dav.request("DELETE", href, headers=headers)
    if status == 404:
        return {"alreadyGone": True}
    dav.check(status, data, (200, 204))
    return {}


COMMANDS = {
    "version": cmd_version,
    "check": cmd_check,
    "store-password": cmd_store_password,
    "lists": cmd_lists,
    "tasks": cmd_tasks,
    "complete": cmd_complete,
    "add": cmd_add,
    "update": cmd_update,
    "delete": cmd_delete,
    "entry-add": cmd_entry_add,
    "entry-update": cmd_entry_update,
}


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[1] not in COMMANDS:
        print(json.dumps({"ok": False, "error": "bad_request", "message": "command"}))
        return 2
    args = {}
    if len(argv) > 2:
        try:
            args = json.loads(base64.b64decode(argv[2]).decode("utf-8"))
        except (ValueError, UnicodeDecodeError):
            print(json.dumps({"ok": False, "error": "bad_request", "message": "arguments"}))
            return 2
    try:
        result = COMMANDS[argv[1]](args)
        out = {"ok": True}
        out.update(result or {})
    except Fail as exc:
        out = {"ok": False, "error": exc.code, "message": exc.message}
        out.update(exc.extra)
    except Exception as exc:  # never crash without JSON
        out = {"ok": False, "error": "internal", "message": f"{type(exc).__name__}: {exc}"}
    out["request"] = args.get("request", "")
    sys.stdout.write(json.dumps(out, ensure_ascii=False))
    sys.stdout.flush()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
