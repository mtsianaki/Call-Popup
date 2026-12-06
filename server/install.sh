#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="/root/call-popup-backup-${STAMP}"
APP_DIR="/opt/call-popup"
MODULE_DIR="/var/www/html/modules/call_popup"
MENU_DB="/var/www/db/menu.db"
ACL_DB="/var/www/db/acl.db"
MANAGER_CONF="/etc/asterisk/manager.conf"
MANAGER_CUSTOM="/etc/asterisk/manager_custom.conf"
MARKER_BEGIN="; BEGIN CALL_POPUP_INSTALLER"
MARKER_END="; END CALL_POPUP_INSTALLER"
INSTALL_MARKER="$APP_DIR/.managed-by-call-popup"

say() { printf '\n[Call Popup] %s\n' "$*"; }
fail() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

[[ ${EUID:-$(id -u)} -eq 0 ]] || fail "اجرا با کاربر root لازم است."
command -v python3 >/dev/null 2>&1 || fail "python3 پیدا نشد."
command -v sqlite3 >/dev/null 2>&1 || fail "sqlite3 پیدا نشد."
command -v asterisk >/dev/null 2>&1 || fail "Asterisk CLI پیدا نشد."
command -v openssl >/dev/null 2>&1 || fail "openssl برای ساخت کلیدهای تصادفی لازم است."
id asterisk >/dev/null 2>&1 || fail "کاربر سیستمی asterisk پیدا نشد."
command -v php >/dev/null 2>&1 || fail "PHP پیدا نشد."
php -r 'exit(class_exists("SQLite3") ? 0 : 1);' || fail "افزونه PHP SQLite3 نصب نیست."
[[ -d /var/www/html/modules ]] || fail "مسیر ماژول‌های Issabel پیدا نشد."
[[ -f "$MENU_DB" && -f "$ACL_DB" ]] || fail "پایگاه‌دادهٔ منو یا ACL ایزابل پیدا نشد."
[[ -f "$MANAGER_CONF" ]] || fail "فایل manager.conf پیدا نشد."
[[ -d "$BASE_DIR/web/modules/call_popup" && -f "$BASE_DIR/daemon/call_popup_service.py" ]] || fail "فایل‌های نصب ناقص‌اند."

if [[ ! -f "$INSTALL_MARKER" ]]; then
    EXISTING_MENU="$(sqlite3 "$MENU_DB" "SELECT id FROM menu WHERE id='call_popup' LIMIT 1;" 2>/dev/null || true)"
    EXISTING_ACL="$(sqlite3 "$ACL_DB" "SELECT id FROM acl_resource WHERE name='call_popup' LIMIT 1;" 2>/dev/null || true)"
    [[ -z "$EXISTING_MENU" && -z "$EXISTING_ACL" && ! -e "$MODULE_DIR" && ! -e "$APP_DIR" && \
       ! -e /etc/call-popup/config.json && ! -e /etc/systemd/system/call-popup.service ]] || \
        fail "یک ماژول یا تنظیم Call Popup از قبل وجود دارد؛ ابتدا آن را بررسی و نسخهٔ قبلی را حذف کنید."
fi

python3 - "$BASE_DIR/daemon/call_popup_service.py" <<'PY'
import ast,sys
ast.parse(open(sys.argv[1],encoding='utf-8').read(),filename=sys.argv[1])
PY
while IFS= read -r -d '' php_file; do
    php -l "$php_file" >/dev/null || fail "خطای نگارشی PHP در $php_file"
done < <(find "$BASE_DIR/web/modules/call_popup" -type f -name '*.php' -print0)

if grep -Eq '^\[call_popup\][[:space:]]*$' "$MANAGER_CUSTOM" 2>/dev/null && ! grep -q "$MARKER_BEGIN" "$MANAGER_CUSTOM"; then
    fail "کاربر AMI با نام call_popup از قبل وجود دارد؛ قبل از نصب بررسی کنید."
fi

say "ساخت نسخهٔ پشتیبان در $BACKUP"
mkdir -p "$BACKUP"
for path in "$MANAGER_CONF" "$MANAGER_CUSTOM" "$MODULE_DIR" "$APP_DIR" /etc/call-popup "$MENU_DB" "$ACL_DB" /etc/systemd/system/call-popup.service; do
    if [[ -e "$path" ]]; then
        name="$(echo "$path" | sed 's#^/##; s#/#__#g')"
        cp -a "$path" "$BACKUP/$name"
    fi
done

mkdir -p "$APP_DIR/daemon" "$APP_DIR/data" "$APP_DIR/schema" /etc/call-popup
install -m 0644 "$BASE_DIR/daemon/call_popup_service.py" "$APP_DIR/daemon/call_popup_service.py"
install -m 0644 "$BASE_DIR/schema/schema.sql" "$APP_DIR/schema/schema.sql"
sqlite3 "$APP_DIR/data/call-popup.sqlite3" < "$BASE_DIR/schema/schema.sql"
python3 - "$APP_DIR/data/call-popup.sqlite3" <<'PY'
import sqlite3,sys
path=sys.argv[1]
migrations={
    "service_seen_at": "TEXT NOT NULL DEFAULT ''",
    "service_computer_name": "TEXT NOT NULL DEFAULT ''",
    "service_version": "TEXT NOT NULL DEFAULT ''",
    "service_ui_running": "INTEGER NOT NULL DEFAULT 0",
    "service_error": "TEXT NOT NULL DEFAULT ''",
}
with sqlite3.connect(path) as con:
    columns={row[1] for row in con.execute("PRAGMA table_info(devices)")}
    for name,definition in migrations.items():
        if name not in columns:
            con.execute("ALTER TABLE devices ADD COLUMN {} {}".format(name,definition))
PY

AMI_SECRET="$(openssl rand -hex 32)"
mkdir -p "$(dirname "$MANAGER_CUSTOM")"
touch "$MANAGER_CUSTOM"
python3 - "$MANAGER_CUSTOM" "$MARKER_BEGIN" "$MARKER_END" "$AMI_SECRET" <<'PY'
from pathlib import Path
import re,sys
p=Path(sys.argv[1]); begin=sys.argv[2]; end=sys.argv[3]; secret=sys.argv[4]
text=p.read_text(encoding='utf-8',errors='ignore')
text=re.sub(re.escape(begin)+r'.*?'+re.escape(end)+r'\n?', '', text, flags=re.S).rstrip()
block='''; BEGIN CALL_POPUP_INSTALLER
[call_popup]
secret={secret}
deny=0.0.0.0/0.0.0.0
permit=127.0.0.1/255.255.255.255
read=system,call,agent,reporting
write=agent
; END CALL_POPUP_INSTALLER'''.format(secret=secret)
p.write_text((text+'\n\n' if text else '')+block+'\n',encoding='utf-8')
PY

if ! grep -Eq '^[[:space:]]*#(try)?include[[:space:]].*manager_custom\.conf' "$MANAGER_CONF"; then
    python3 - "$MANAGER_CONF" <<'PY'
from pathlib import Path
import re,sys
p=Path(sys.argv[1]); text=p.read_text(encoding='utf-8',errors='ignore')
begin='; BEGIN CALL_POPUP_INSTALLER INCLUDE'; end='; END CALL_POPUP_INSTALLER INCLUDE'
text=re.sub(re.escape(begin)+r'.*?'+re.escape(end)+r'\n?', '', text, flags=re.S).rstrip()
text += '\n\n'+begin+'\n#include manager_custom.conf\n'+end+'\n'
p.write_text(text,encoding='utf-8')
PY
fi

python3 - "/etc/call-popup/config.json" "$AMI_SECRET" <<'PY'
import json,os,sys
path,secret=sys.argv[1],sys.argv[2]
data={"db_path":"/opt/call-popup/data/call-popup.sqlite3","ami_host":"127.0.0.1","ami_port":5038,"ami_user":"call_popup","ami_secret":secret,"queue_prefix":"9","extension_sync_seconds":300,"event_retention_days":14}
with open(path,'w',encoding='utf-8') as f: json.dump(data,f)
os.chmod(path,0o640)
PY
unset AMI_SECRET

install -m 0644 "$BASE_DIR/systemd/call-popup.service" /etc/systemd/system/call-popup.service
rm -rf "$MODULE_DIR"
mkdir -p "$MODULE_DIR"
cp -a "$BASE_DIR/web/modules/call_popup/." "$MODULE_DIR/"

chown root:asterisk "$APP_DIR" "$APP_DIR/daemon" "$APP_DIR/schema" "$APP_DIR/daemon/call_popup_service.py" "$APP_DIR/schema/schema.sql" "$MODULE_DIR"
chown -R root:asterisk "$MODULE_DIR"
chown asterisk:asterisk "$APP_DIR/data" "$APP_DIR/data/call-popup.sqlite3"
chown root:asterisk /etc/call-popup/config.json "$MANAGER_CUSTOM"
chown root:asterisk /etc/call-popup
chmod 0755 "$APP_DIR" "$APP_DIR/daemon" "$APP_DIR/schema"
chmod 0770 "$APP_DIR/data"
chmod 0750 /etc/call-popup
chmod 0640 /etc/call-popup/config.json "$MANAGER_CUSTOM"
chmod 0660 "$APP_DIR/data/call-popup.sqlite3"
chmod 0644 "$APP_DIR/daemon/call_popup_service.py" "$APP_DIR/schema/schema.sql"
find "$MODULE_DIR" -type d -exec chmod 0755 {} +
find "$MODULE_DIR" -type f -exec chmod 0644 {} +
touch "$INSTALL_MARKER"
chown root:asterisk "$INSTALL_MARKER"
chmod 0644 "$INSTALL_MARKER"

say "ثبت منوی Call Popup در Issabel"
PARENT="pbxconfig"
[[ -n "$(sqlite3 "$MENU_DB" "SELECT id FROM menu WHERE id='pbxconfig' LIMIT 1;" 2>/dev/null)" ]] || PARENT=""
sqlite3 "$MENU_DB" "DELETE FROM menu WHERE id='call_popup';"
sqlite3 "$MENU_DB" "INSERT INTO menu(id,IdParent,Link,Name,Type,order_no) VALUES('call_popup','$PARENT','','Call Popup','module',91);"
ADMIN_GROUP="$(sqlite3 "$ACL_DB" "SELECT id FROM acl_group WHERE lower(name)='administrator' LIMIT 1;" 2>/dev/null || true)"
ADMIN_GROUP="${ADMIN_GROUP:-1}"
RID="$(sqlite3 "$ACL_DB" "SELECT id FROM acl_resource WHERE name='call_popup' LIMIT 1;" 2>/dev/null || true)"
if [[ -z "$RID" ]]; then
    sqlite3 "$ACL_DB" "INSERT INTO acl_resource(name,description) VALUES('call_popup','Call Popup');"
    RID="$(sqlite3 "$ACL_DB" "SELECT id FROM acl_resource WHERE name='call_popup' LIMIT 1;" )"
fi
EXISTS="$(sqlite3 "$ACL_DB" "SELECT id FROM acl_group_permission WHERE id_action=1 AND id_group=$ADMIN_GROUP AND id_resource=$RID LIMIT 1;" 2>/dev/null || true)"
[[ -n "$EXISTS" ]] || sqlite3 "$ACL_DB" "INSERT INTO acl_group_permission(id_action,id_group,id_resource) VALUES(1,$ADMIN_GROUP,$RID);"

if [[ -d /var/lib/asterisk/agi-bin/busy-assistant ]]; then
    say "به‌روزرسانی تشخیص وضعیت صف Busy Assistant با پشتیبان‌گیری"
    if ! python3 "$BASE_DIR/../integration/patch_busy_assistant.py" --target-dir /var/lib/asterisk/agi-bin/busy-assistant; then
        say "فایل‌های Busy Assistant با نسخهٔ مورد انتظار تطبیق نداشتند؛ هیچ patchی روی آن‌ها اعمال نشد. اعلان صف از AMI همچنان فعال است."
    fi
fi

say "راه‌اندازی سرویس"
asterisk -rx "manager reload" >/dev/null
systemctl daemon-reload
systemctl enable --now call-popup.service
systemctl reload httpd >/dev/null 2>&1 || true

say "نصب کامل شد"
printf '%s\n' \
  "منو: Issabel → Call Popup" \
  "مسیر کلاینت API: https://<PBX-host>/modules/call_popup/api/" \
  "فایل پشتیبان: $BACKUP" \
  "سرویس: call-popup.service"
