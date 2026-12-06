<?php
function cpPageExtensions()
{
    $db = cpDb();
    $message = '';
    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        if (!cpCsrfValid()) $message = cpFlash('درخواست منقضی یا نامعتبر است؛ صفحه را تازه‌سازی کنید.','err');
        elseif (cpPost('action') === 'sync') {
            cpSetSetting('extension_sync_requested', date('c'));
            $message = cpFlash('درخواست همگام‌سازی ثبت شد؛ فهرست پس از اجرای چرخهٔ بعدی سرویس تازه می‌شود.');
        } elseif (cpPost('action') === 'save_extension') {
            $extension = cpPost('extension');
            $name = cpLimitText(cpPost('display_name'),100);
            $enabled = cpBool('enabled');
            $st = $db->prepare('UPDATE extensions SET display_name=:name,enabled=:enabled,updated_at=datetime(\'now\') WHERE extension=:extension AND present=1');
            $st->bindValue(':name',$name,SQLITE3_TEXT);
            $st->bindValue(':enabled',$enabled,SQLITE3_INTEGER);
            $st->bindValue(':extension',$extension,SQLITE3_TEXT);
            $st->execute();
            $message = cpFlash($db->changes() ? 'تنظیمات داخلی ذخیره شد.' : 'داخلی پیدا نشد یا تغییری اعمال نشد.','ok');
        }
    }
    $body = $message.'<div class="cp-form"><form method="post">'.cpCsrfField().'<input type="hidden" name="action" value="sync"><button class="cp-btn" type="submit">همگام‌سازی با Issabel</button> <span class="cp-muted">این عملیات فقط داخلی‌های موجود را می‌خواند و در تنظیمات داخلی Issabel تغییری نمی‌دهد.</span></form></div>';
    $body .= '<table class="cp-table"><tr><th>داخلی</th><th>نام ثبت‌شده در PBX</th><th>نام نمایشی</th><th>فعال</th><th>کامپیوتر / IP</th><th>عملیات</th></tr>';
    $rs = $db->query('SELECT e.extension,e.pbx_name,e.display_name,e.enabled,e.present,d.computer_name,d.ip_address,d.active AS device_active FROM extensions e LEFT JOIN devices d ON d.extension=e.extension ORDER BY e.extension');
    $rowId=0;
    while ($r = $rs->fetchArray(SQLITE3_ASSOC)) {
        $rowId++;
        $status = (int)$r['present'] ? '<span class="cp-badge on">موجود</span>' : '<span class="cp-badge off">در PBX یافت نشد</span>';
        $machine = $r['computer_name'] ? cpH($r['computer_name']).'<br><span class="cp-ltr">'.cpH($r['ip_address']).'</span>' : '—';
        $formId='extension-form-'.$rowId;
        $body .= '<tr><td class="cp-ltr">'.cpH($r['extension']).'<br>'.$status.'</td><td>'.cpH($r['pbx_name']).'</td><td><input form="'.$formId.'" type="text" name="display_name" value="'.cpH($r['display_name']).'" maxlength="100"></td><td><input form="'.$formId.'" type="checkbox" name="enabled" '.((int)$r['enabled']?'checked':'').'></td><td>'.$machine.'</td><td><form id="'.$formId.'" method="post">'.cpCsrfField().'<input type="hidden" name="action" value="save_extension"><input type="hidden" name="extension" value="'.cpH($r['extension']).'"></form><button class="cp-btn good" form="'.$formId.'" type="submit">ذخیره</button></td></tr>';
    }
    $body .= '</table><p class="cp-muted">فهرست از AMPUSER در Asterisk همگام می‌شود. داخلی‌هایی که از PBX حذف شده‌اند نگه داشته می‌شوند تا نگاشتشان از بین نرود، اما برای اعلان غیرفعال می‌شوند.</p>';
    return cpLayout('مدیریت داخلی‌ها',$body,'extensions');
}
?>
