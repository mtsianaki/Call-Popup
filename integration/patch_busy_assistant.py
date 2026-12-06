#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Safely patch Busy Assistant v1 AGIs for distinct keypad/hangup outcomes."""

import argparse
import datetime
import shutil
import sys
from pathlib import Path


BUSY_OLD = '''    if "result=1" not in dtmf:
        log("USER REJECT QUEUE")
        set_variable("MISSED_EVENT", "USER_REJECT")
        set_variable("BUSY_NOTIFY", "YES")
        return
'''
BUSY_NEW = '''    if "result=1" not in dtmf:
        if "result=-1" in dtmf:
            missed_event = "CALLER_HANGUP_PROMPT"
            log("CALLER HUNG UP DURING BUSY PROMPT")
        else:
            missed_event = "USER_REJECT"
            log("CALLER DID NOT ENTER BUSY ASSISTANT QUEUE")
        set_variable("MISSED_EVENT", missed_event)
        set_variable("BUSY_NOTIFY", "YES")
        return
'''
QUEUE_OLD = '''        if queue_status in ("TIMEOUT", "ABANDON", "FULL", "JOINEMPTY", "LEAVEEMPTY", ""):
            event = "QUEUE_TIMEOUT"
        else:
            event = queue_status
'''
QUEUE_NEW = '''        if queue_status == "ABANDON":
            event = "QUEUE_HANGUP"
        elif queue_status in ("TIMEOUT", "FULL", "JOINEMPTY", "LEAVEEMPTY", ""):
            event = "QUEUE_TIMEOUT"
        else:
            event = queue_status
'''
TEXT_OLD = '''        "QUEUE_HANGUP": "☎️ تماس‌گیرنده هنگام انتظار تماس را قطع کرد.",
        "USER_REJECT": "ℹ️ تماس‌گیرنده وارد صف انتظار نشد.",
'''
TEXT_NEW = '''        "QUEUE_HANGUP": "☎️ تماس‌گیرنده هنگام انتظار تماس را قطع کرد.",
        "CALLER_HANGUP_PROMPT": "☎️ تماس‌گیرنده هنگام پخش پیام اشغال تماس را قطع کرد.",
        "USER_REJECT": "ℹ️ تماس‌گیرنده وارد صف انتظار نشد.",
'''
ANSWERED_OLD = '''    if answered and answered != "0" and event not in (
        "TIMEOUT", "QUEUE_TIMEOUT", "QUEUE_HANGUP", "USER_REJECT", "BUSY"
    ):
'''
ANSWERED_NEW = '''    if answered and answered != "0" and event not in (
        "TIMEOUT", "QUEUE_TIMEOUT", "QUEUE_HANGUP", "USER_REJECT", "CALLER_HANGUP_PROMPT", "BUSY"
    ):
'''


def replace_once(text, old, new, label):
    count = text.count(old)
    if count != 1:
        raise ValueError("{}: expected one known code block, found {}".format(label, count))
    return text.replace(old, new, 1)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--target-dir", default="/var/lib/asterisk/agi-bin/busy-assistant")
    parser.add_argument("--restore", action="store_true", help="restore the latest paired Call Popup backup")
    args = parser.parse_args()
    root = Path(args.target_dir)
    busy_path = root / "busy_assistant.py"
    miss_path = root / "misscall_engine.py"
    if args.restore:
        busy_backups = {p.name.rsplit(".bak-call-popup-",1)[-1]:p for p in root.glob("busy_assistant.py.bak-call-popup-*")}
        miss_backups = {p.name.rsplit(".bak-call-popup-",1)[-1]:p for p in root.glob("misscall_engine.py.bak-call-popup-*")}
        common = sorted(set(busy_backups) & set(miss_backups))
        if not common:
            print("No paired Call Popup backups found.", file=sys.stderr)
            return 2
        stamp = common[-1]
        shutil.copy2(str(busy_backups[stamp]), str(busy_path))
        shutil.copy2(str(miss_backups[stamp]), str(miss_path))
        print("Restored Busy Assistant AGIs from backup {}".format(stamp))
        return 0
    if not busy_path.exists() and not miss_path.exists():
        print("Busy Assistant AGIs not found; integration patch skipped.")
        return 0
    if not busy_path.is_file() or not miss_path.is_file():
        print("Busy Assistant v1 AGIs are incomplete; no files were changed.", file=sys.stderr)
        return 2
    busy_text = busy_path.read_text(encoding="utf-8")
    miss_text = miss_path.read_text(encoding="utf-8")
    try:
        busy_text = replace_once(busy_text, BUSY_OLD, BUSY_NEW, "busy_assistant.py keypad handler")
        busy_text = replace_once(busy_text, QUEUE_OLD, QUEUE_NEW, "busy_assistant.py queue result handler")
        miss_text = replace_once(miss_text, TEXT_OLD, TEXT_NEW, "misscall_engine.py event text")
        miss_text = replace_once(miss_text, ANSWERED_OLD, ANSWERED_NEW, "misscall_engine.py answered-call filter")
    except ValueError as exc:
        print("No files were changed: {}".format(exc), file=sys.stderr)
        return 2
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    for path in (busy_path, miss_path):
        shutil.copy2(str(path), str(path)+".bak-call-popup-"+stamp)
    busy_path.write_text(busy_text, encoding="utf-8")
    miss_path.write_text(miss_text, encoding="utf-8")
    print("Patched Busy Assistant AGIs. Backups use .bak-call-popup-{}".format(stamp))
    return 0


if __name__ == "__main__":
    sys.exit(main())
