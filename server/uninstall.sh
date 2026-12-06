#!/usr/bin/env bash
set -euo pipefail
[[ ${EUID:-$(id -u)} -eq 0 ]] || { echo "Run as root" >&2; exit 1; }
REMOVE_DATA="${1:-keep}"
MENU_DB=/var/www/db/menu.db
ACL_DB=/var/www/db/acl.db
MANAGER_CONF=/etc/asterisk/manager.conf
MANAGER_CUSTOM=/etc/asterisk/manager_custom.conf

systemctl disable --now call-popup.service >/dev/null 2>&1 || true
python3 - "$MANAGER_CUSTOM" <<'PY'
from pathlib import Path
import re,sys
p=Path(sys.argv[1])
if p.exists():
    t=p.read_text(encoding='utf-8',errors='ignore')
    t=re.sub(r'; BEGIN CALL_POPUP_INSTALLER.*?; END CALL_POPUP_INSTALLER\n?', '', t, flags=re.S)
    p.write_text(t.rstrip()+'\n',encoding='utf-8')
PY
python3 - "$MANAGER_CONF" <<'PY'
from pathlib import Path
import re,sys
p=Path(sys.argv[1])
if p.exists():
    t=p.read_text(encoding='utf-8',errors='ignore')
    t=re.sub(r'; BEGIN CALL_POPUP_INSTALLER INCLUDE.*?; END CALL_POPUP_INSTALLER INCLUDE\n?', '', t, flags=re.S)
    p.write_text(t.rstrip()+'\n',encoding='utf-8')
PY
if [[ -f "$MENU_DB" ]]; then sqlite3 "$MENU_DB" "DELETE FROM menu WHERE id='call_popup';"; fi
if [[ -f "$ACL_DB" ]]; then
    RID="$(sqlite3 "$ACL_DB" "SELECT id FROM acl_resource WHERE name='call_popup' LIMIT 1;" 2>/dev/null || true)"
    if [[ -n "$RID" ]]; then
        sqlite3 "$ACL_DB" "DELETE FROM acl_group_permission WHERE id_resource=$RID; DELETE FROM acl_user_permission WHERE id_resource=$RID; DELETE FROM acl_resource WHERE id=$RID;"
    fi
fi
rm -rf /var/www/html/modules/call_popup
rm -f /etc/systemd/system/call-popup.service
rm -rf /opt/call-popup/daemon /opt/call-popup/schema /etc/call-popup
rm -f /opt/call-popup/.managed-by-call-popup
if [[ "$REMOVE_DATA" == "remove-data" ]]; then rm -rf /opt/call-popup/data /opt/call-popup; fi
asterisk -rx "manager reload" >/dev/null 2>&1 || true
systemctl daemon-reload
systemctl reload httpd >/dev/null 2>&1 || true
echo "Call Popup removed. Database is preserved unless you passed remove-data. Installer and Busy Assistant backups were preserved."
