#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""AMI event collector and extension/queue synchronizer for Call Popup."""

import hashlib
import json
import logging
import os
import re
import select
import socket
import sqlite3
import subprocess
import time
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path


CONFIG_PATH = os.environ.get("CALL_POPUP_CONFIG", "/etc/call-popup/config.json")
DEFAULTS = {
    "db_path": "/opt/call-popup/data/call-popup.sqlite3",
    "ami_host": "127.0.0.1",
    "ami_port": 5038,
    "ami_user": "call_popup",
    "ami_secret": "",
    "queue_prefix": "9",
    "extension_sync_seconds": 300,
    "event_retention_days": 14,
}
LOG = logging.getLogger("call_popup")


def now_text():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def load_config():
    cfg = dict(DEFAULTS)
    with open(CONFIG_PATH, "r", encoding="utf-8") as f:
        raw = json.load(f)
    cfg.update(raw)
    cfg["ami_port"] = int(cfg["ami_port"])
    cfg["extension_sync_seconds"] = max(60, int(cfg["extension_sync_seconds"]))
    cfg["event_retention_days"] = max(1, int(cfg["event_retention_days"]))
    return cfg


class Store:
    def __init__(self, path):
        self.path = path
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        schema = Path(__file__).resolve().parents[1] / "schema" / "schema.sql"
        with sqlite3.connect(path, timeout=10) as con:
            con.execute("PRAGMA journal_mode=WAL")
            con.execute("PRAGMA foreign_keys=ON")
            con.executescript(schema.read_text(encoding="utf-8"))
            columns = {row[1] for row in con.execute("PRAGMA table_info(queues)").fetchall()}
            if "queue_type" not in columns:
                con.execute("ALTER TABLE queues ADD COLUMN queue_type TEXT NOT NULL DEFAULT 'auto'")
            if "target_extension" not in columns:
                con.execute("ALTER TABLE queues ADD COLUMN target_extension TEXT NOT NULL DEFAULT ''")
            device_columns = {row[1] for row in con.execute("PRAGMA table_info(devices)").fetchall()}
            device_migrations = (
                ("service_seen_at", "TEXT NOT NULL DEFAULT ''"),
                ("service_computer_name", "TEXT NOT NULL DEFAULT ''"),
                ("service_version", "TEXT NOT NULL DEFAULT ''"),
                ("service_ui_running", "INTEGER NOT NULL DEFAULT 0"),
                ("service_error", "TEXT NOT NULL DEFAULT ''"),
            )
            for name, definition in device_migrations:
                if name not in device_columns:
                    con.execute("ALTER TABLE devices ADD COLUMN {} {}".format(name, definition))

    def connect(self):
        con = sqlite3.connect(self.path, timeout=10)
        con.row_factory = sqlite3.Row
        con.execute("PRAGMA busy_timeout=10000")
        con.execute("PRAGMA foreign_keys=ON")
        return con

    @contextmanager
    def connection(self):
        con = self.connect()
        try:
            yield con
            con.commit()
        except Exception:
            con.rollback()
            raise
        finally:
            con.close()

    def status(self, key, value):
        with self.connection() as con:
            con.execute(
                "INSERT INTO service_status(key,value,updated_at) VALUES(?,?,?) "
                "ON CONFLICT(key) DO UPDATE SET value=excluded.value,updated_at=excluded.updated_at",
                (key, str(value), now_text()),
            )

    def setting(self, key, default=""):
        with self.connection() as con:
            row = con.execute("SELECT value FROM settings WHERE key=?", (key,)).fetchone()
            return str(row[0]) if row else default

    def request_sync_pending(self):
        with self.connection() as con:
            row = con.execute(
                "SELECT value FROM settings WHERE key='extension_sync_requested'"
            ).fetchone()
            if not row or not row[0]:
                return False
            con.execute(
                "UPDATE settings SET value='',updated_at=? WHERE key='extension_sync_requested'",
                (now_text(),),
            )
            return True

    def extension_known(self, extension):
        with self.connection() as con:
            row = con.execute(
                "SELECT 1 FROM extensions WHERE extension=? AND present=1", (extension,)
            ).fetchone()
            return row is not None

    def update_queue(self, queue_name, display_name=None):
        if not queue_name:
            return
        label = display_name if display_name is not None else queue_name
        with self.connection() as con:
            con.execute(
                "INSERT INTO queues(queue_name,display_name,last_seen_at) VALUES(?,?,?) "
                "ON CONFLICT(queue_name) DO UPDATE SET last_seen_at=excluded.last_seen_at",
                (queue_name, label, now_text()),
            )

    def update_queue_member(self, queue_name, interface, extension, remove=False):
        if not queue_name or not extension:
            return
        self.update_queue(queue_name)
        with self.connection() as con:
            if remove:
                con.execute(
                    "DELETE FROM queue_members WHERE queue_name=? AND extension=?",
                    (queue_name, extension),
                )
            else:
                con.execute(
                    "INSERT INTO queue_members(queue_name,extension,interface,updated_at) "
                    "VALUES(?,?,?,?) ON CONFLICT(queue_name,extension) DO UPDATE SET "
                    "interface=excluded.interface,updated_at=excluded.updated_at",
                    (queue_name, extension, interface, now_text()),
                )

    def replace_queue_members(self, members):
        with self.connection() as con:
            con.execute("DELETE FROM queue_members")
            for queue_name, entries in members.items():
                for interface, extension in entries:
                    extension = safe_extension(extension)
                    if not queue_name or not extension:
                        continue
                    con.execute(
                        "INSERT OR REPLACE INTO queue_members(queue_name,extension,interface,updated_at) VALUES(?,?,?,?)",
                        (queue_name, extension, interface, now_text()),
                    )

    def queue_members(self, queue_name):
        with self.connection() as con:
            rows = con.execute(
                "SELECT extension FROM queue_members WHERE queue_name=? ORDER BY extension",
                (queue_name,),
            ).fetchall()
            return [r[0] for r in rows]

    def queue_type(self, queue_name):
        with self.connection() as con:
            row = con.execute("SELECT queue_type FROM queues WHERE queue_name=?", (queue_name,)).fetchone()
            return row[0] if row and row[0] else "auto"

    def queue_target(self, queue_name):
        with self.connection() as con:
            row=con.execute("SELECT target_extension FROM queues WHERE queue_name=?", (queue_name,)).fetchone()
            return safe_extension(row[0]) if row and row[0] else ""

    def caller_name(self, number, event_name):
        number = (number or "").strip()
        event_name = (event_name or "").strip()
        if number:
            with self.connection() as con:
                row = con.execute(
                    "SELECT display_name,pbx_name FROM extensions WHERE extension=? AND present=1",
                    (number,),
                ).fetchone()
            if row:
                return row[0] or row[1] or event_name or number
        return event_name or number or "نامشخص"

    def add_event(self, call_id, extension, status, caller_number="", caller_name="", queue_name=""):
        if not call_id or not extension:
            return
        with self.connection() as con:
            global_setting = con.execute(
                "SELECT value FROM settings WHERE key='events_enabled'"
            ).fetchone()
            if global_setting and global_setting[0] != "1":
                return
            if queue_name:
                queue_setting = con.execute(
                    "SELECT enabled FROM queues WHERE queue_name=?", (queue_name,)
                ).fetchone()
                if queue_setting and not queue_setting[0]:
                    return
            ext_row = con.execute(
                "SELECT e.display_name,e.pbx_name,e.enabled,e.present,d.active "
                "FROM extensions e JOIN devices d ON d.extension=e.extension "
                "WHERE e.extension=? LIMIT 1",
                (extension,),
            ).fetchone()
            if not ext_row or not ext_row[2] or not ext_row[3] or not ext_row[4]:
                return
            resolved_caller = self.caller_name(caller_number, caller_name)
            raw_key = "|".join((call_id, extension, status, queue_name or ""))
            event_key = hashlib.sha256(raw_key.encode("utf-8")).hexdigest()
            con.execute(
                "INSERT OR IGNORE INTO call_events(event_key,call_id,extension,status,caller_number,caller_name,queue_name,created_at) "
                "VALUES(?,?,?,?,?,?,?,datetime('now'))",
                (event_key, call_id, extension, status, caller_number or "", resolved_caller, queue_name or ""),
            )

    def cleanup(self, days):
        with self.connection() as con:
            con.execute(
                "DELETE FROM call_events WHERE created_at < datetime('now', ?)",
                ("-{} days".format(days),),
            )


def safe_extension(value):
    value = (value or "").strip()
    if not value or len(value) > 64 or not re.fullmatch(r"[A-Za-z0-9_.-]+", value):
        return ""
    return value


def extension_from_channel(channel):
    if not channel or "/" not in channel:
        return ""
    target = channel.split("/", 1)[1]
    target = target.split("@", 1)[0].split("-", 1)[0].split(";", 1)[0]
    return safe_extension(target)


def extension_from_interface(interface):
    return extension_from_channel(interface)


def parse_packet(raw):
    packet = {}
    for line in raw.decode("utf-8", errors="replace").splitlines():
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        key = key.strip()
        if key:
            packet[key] = value.strip()
    return packet


def sync_extensions(store):
    try:
        result = subprocess.run(
            ["asterisk", "-rx", "database show AMPUSER"],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            universal_newlines=True,
            timeout=15,
            check=False,
        )
    except Exception as exc:
        LOG.warning("Extension sync failed (%s: %s)", type(exc).__name__, exc)
        return 0
    found = {}
    pattern = re.compile(r"^\s*/AMPUSER/([^/]+)/cidname\s*:\s*(.*?)\s*$", re.I)
    for line in result.stdout.splitlines():
        match = pattern.match(line)
        if match:
            extension = safe_extension(match.group(1))
            if extension:
                found[extension] = match.group(2).strip()
    if result.returncode != 0 and not found:
        LOG.warning("Extension sync returned no entries (asterisk CLI exit=%s)", result.returncode)
        return 0
    if not found:
        LOG.warning("Extension sync returned no AMPUSER/cidname records; existing mappings were retained")
        return 0
    with store.connection() as con:
        con.execute("UPDATE extensions SET present=0")
        for extension, pbx_name in found.items():
            old = con.execute(
                "SELECT pbx_name,display_name FROM extensions WHERE extension=?", (extension,)
            ).fetchone()
            display_name = pbx_name if not old or not old[1] or old[1] == old[0] else old[1]
            con.execute(
                "INSERT INTO extensions(extension,pbx_name,display_name,enabled,present,updated_at) "
                "VALUES(?,?,?,?,1,?) ON CONFLICT(extension) DO UPDATE SET "
                "pbx_name=excluded.pbx_name,display_name=?,present=1,updated_at=excluded.updated_at",
                (extension, pbx_name, display_name, 1, now_text(), display_name),
            )
    store.status("last_extension_sync", now_text())
    LOG.info("Synchronized %d PBX extension(s)", len(found))
    return len(found)


class CallState:
    def __init__(self):
        self.calls = {}
        self.unique_to_call = {}
        self.last_prune = time.time()

    def get(self, packet):
        unique_id = packet.get("Uniqueid", "")
        linked_id = packet.get("Linkedid", "") or self.unique_to_call.get(unique_id, "") or unique_id
        if not linked_id:
            return "", None
        state = self.calls.setdefault(
            linked_id,
            {"caller_number": "", "caller_name": "", "target": "", "busy_target": "", "missed_event": "", "busy_notify": "", "queue": "", "final": False, "last_seen": time.time()},
        )
        state["last_seen"] = time.time()
        if unique_id:
            self.unique_to_call[unique_id] = linked_id
        caller_number = packet.get("CallerIDNum", "").strip()
        caller_name = packet.get("CallerIDName", "").strip()
        if caller_number:
            state["caller_number"] = caller_number
        if caller_name:
            state["caller_name"] = caller_name
        return linked_id, state

    def prune(self):
        cutoff = time.time() - 6 * 60 * 60
        expired = [key for key, value in self.calls.items() if value["last_seen"] < cutoff]
        for key in expired:
            self.calls.pop(key, None)
        if expired:
            expired_set = set(expired)
            stale = [key for key, value in self.unique_to_call.items() if value in expired_set]
            for key in stale:
                self.unique_to_call.pop(key, None)


class EventRouter:
    def __init__(self, store, config):
        self.store = store
        self.config = config
        self.state = CallState()
        self.queue_snapshot = None

    def _targets_for_queue(self, queue_name):
        prefix = self.store.setting("busy_queue_prefix", self.config.get("queue_prefix", "9"))
        qtype = self.store.queue_type(queue_name)
        if qtype == "busy_assistant":
            target = self.store.queue_target(queue_name)
            if not target and prefix and queue_name.startswith(prefix):
                target = safe_extension(queue_name[len(prefix):])
            return ([target], True) if target and self.store.extension_known(target) else ([], True)
        if qtype == "auto" and prefix and queue_name.startswith(prefix):
            suffix = safe_extension(queue_name[len(prefix):])
            if suffix and self.store.extension_known(suffix):
                return [suffix], True
        return self.store.queue_members(queue_name), False

    def _add_for_targets(self, call_id, targets, status, state, queue_name=""):
        for extension in set(safe_extension(x) for x in targets):
            if extension:
                self.store.add_event(
                    call_id, extension, status, state.get("caller_number", ""),
                    state.get("caller_name", ""), queue_name,
                )

    def handle(self, packet):
        event = packet.get("Event", "")
        call_id, state = self.state.get(packet)
        action_id = packet.get("ActionID", "")
        if packet.get("Response", "").lower() == "error" and action_id == "call-popup-queue-sync":
            self.store.status("queue_sync_error", packet.get("Message", "QueueStatus was rejected")[:250])
        if event == "DialBegin" and state is not None:
            extension = extension_from_channel(packet.get("DestChannel", ""))
            if extension and self.store.extension_known(extension):
                state["target"] = extension
                self.store.add_event(call_id, extension, "ringing", state["caller_number"], state["caller_name"])
        elif event == "QueueCallerJoin" and state is not None:
            queue_name = packet.get("Queue", "").strip()
            if queue_name:
                self.store.update_queue(queue_name)
                state["queue"] = queue_name
                targets, busy = self._targets_for_queue(queue_name)
                self._add_for_targets(
                    call_id, targets, "busy_queue_join" if busy else "queue_join", state, queue_name
                )
        elif event == "QueueCallerAbandon" and state is not None:
            queue_name = packet.get("Queue", "").strip() or state.get("queue", "")
            if queue_name:
                targets, busy = self._targets_for_queue(queue_name)
                self._add_for_targets(
                    call_id, targets, "busy_queue_abandoned" if busy else "queue_abandoned", state, queue_name
                )
        elif event == "QueueParams":
            queue_name = packet.get("Queue", "").strip()
            if queue_name:
                self.store.update_queue(queue_name)
                if self.queue_snapshot is None:
                    self.queue_snapshot = {}
        elif event in ("QueueMember", "QueueMemberAdded", "QueueMemberRemoved"):
            queue_name = packet.get("Queue", "").strip()
            interface = packet.get("Interface", "") or packet.get("Location", "")
            extension = extension_from_interface(interface)
            if event == "QueueMember" and self.queue_snapshot is not None and (action_id == "call-popup-queue-sync" or not action_id):
                self.queue_snapshot.setdefault(queue_name, []).append((interface, extension))
            elif event == "QueueMember" or event == "QueueMemberAdded":
                self.store.update_queue_member(queue_name, interface, extension)
            else:
                self.store.update_queue_member(queue_name, interface, extension, remove=True)
        elif event == "QueueStatusComplete":
            self.store.replace_queue_members(self.queue_snapshot or {})
            self.queue_snapshot = None
            self.store.status("last_queue_sync", now_text())
            self.store.status("queue_sync_error", "")
        elif event == "VarSet" and state is not None:
            variable = packet.get("Variable", "").strip().upper().lstrip("_")
            value = packet.get("Value", "").strip()
            if variable == "EXTTOCALL":
                state["target"] = safe_extension(value)
            elif variable == "BUSY_QUEUE_EXT":
                state["busy_target"] = safe_extension(value)
            elif variable == "MISSED_EVENT":
                state["missed_event"] = value.upper()
            elif variable == "BUSY_NOTIFY":
                state["busy_notify"] = value.upper()
        elif event == "Hangup" and state is not None:
            missed = state.get("missed_event", "")
            if state.get("busy_notify") == "YES" and missed and not state.get("final"):
                target = state.get("busy_target") or state.get("target", "")
                status_map = {
                    "USER_REJECT": "busy_no_key",
                    "CALLER_HANGUP_PROMPT": "busy_caller_hangup",
                    "QUEUE_TIMEOUT": "busy_queue_timeout",
                    "QUEUE_HANGUP": "busy_queue_abandoned",
                    "BUSY": "missed_busy",
                    "NOANSWER": "missed_no_answer",
                }
                status = status_map.get(missed, "missed")
                if target:
                    self.store.add_event(
                        call_id, target, status, state.get("caller_number", ""),
                        state.get("caller_name", ""), state.get("queue", ""),
                    )
                state["final"] = True
        interesting_var = event == "VarSet" and packet.get("Variable", "").strip().upper().lstrip("_") in ("EXTTOCALL", "BUSY_QUEUE_EXT", "MISSED_EVENT", "BUSY_NOTIFY")
        if event in ("DialBegin", "QueueCallerJoin", "QueueCallerAbandon", "Hangup", "QueueParams", "QueueMember", "QueueMemberAdded", "QueueMemberRemoved", "QueueStatusComplete") or interesting_var:
            self.store.status("last_event_at", now_text())
        if time.time() - self.state.last_prune >= 300:
            self.state.prune()
            self.state.last_prune = time.time()


def read_packets(sock, stop):
    pending = bytearray()
    while not stop():
        readable, _, _ = select.select([sock], [], [], 1.0)
        if not readable:
            yield None
            continue
        try:
            chunk = sock.recv(65536)
        except BlockingIOError:
            continue
        if not chunk:
            return
        pending.extend(chunk)
        while True:
            pos = pending.find(b"\r\n\r\n")
            sep_len = 4
            if pos < 0:
                pos = pending.find(b"\n\n")
                sep_len = 2
            if pos < 0:
                break
            raw = bytes(pending[:pos])
            del pending[:pos + sep_len]
            packet = parse_packet(raw)
            if packet:
                yield packet


def send_action(sock, **headers):
    lines = ["{}: {}".format(k, v) for k, v in headers.items()]
    sock.sendall(("\r\n".join(lines) + "\r\n\r\n").encode("ascii", errors="replace"))


def run_manager(store, config, router, stop=lambda: False):
    sock = socket.create_connection((config["ami_host"], config["ami_port"]), timeout=10)
    sock.setblocking(False)
    send_action(sock, Action="Login", Username=config["ami_user"], Secret=config["ami_secret"], Events="on")
    logged_in = False
    deadline = time.time() + 15
    try:
        for packet in read_packets(sock, stop):
            if stop():
                return
            if packet is None:
                if time.time() > deadline:
                    raise TimeoutError("AMI login response timed out")
                continue
            if packet.get("Response", "").lower() == "success":
                logged_in = True
                break
            if packet.get("Response", "").lower() == "error":
                raise RuntimeError("AMI login was rejected")
            router.handle(packet)
        if not logged_in:
            raise RuntimeError("AMI connection closed before login")
        store.status("ami_connected", "1")
        LOG.info("Connected to Asterisk AMI")
        send_action(sock, Action="QueueStatus", ActionID="call-popup-queue-sync")
        next_sync = time.monotonic() + config["extension_sync_seconds"]
        next_ping = time.monotonic() + 30
        next_cleanup = time.monotonic() + 3600
        last_rx = time.monotonic()
        for packet in read_packets(sock, stop):
            if stop():
                break
            if packet is None:
                now = time.monotonic()
                if now >= next_ping:
                    send_action(sock, Action="Ping", ActionID="call-popup-ping")
                    next_ping = now + 30
                if now - last_rx > 90:
                    raise TimeoutError("AMI stream stopped responding")
                sync_requested = store.request_sync_pending()
                if now >= next_sync or sync_requested:
                    sync_extensions(store)
                    send_action(sock, Action="QueueStatus", ActionID="call-popup-queue-sync")
                    next_sync = now + config["extension_sync_seconds"]
                if now >= next_cleanup:
                    store.cleanup(config["event_retention_days"])
                    next_cleanup = now + 3600
                continue
            last_rx = time.monotonic()
            router.handle(packet)
    finally:
        store.status("ami_connected", "0")
        try:
            if logged_in:
                send_action(sock, Action="Logoff")
        except Exception:
            pass
        sock.close()


def main():
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(message)s",
        handlers=[logging.StreamHandler()],
    )
    config = load_config()
    store = Store(config["db_path"])
    sync_extensions(store)
    router = EventRouter(store, config)
    while True:
        try:
            run_manager(store, config, router)
        except KeyboardInterrupt:
            break
        except Exception as exc:
            store.status("ami_connected", "0")
            LOG.warning("AMI connection stopped (%s: %s); retrying", type(exc).__name__, exc)
            time.sleep(5)


if __name__ == "__main__":
    main()
